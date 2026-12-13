import hmac
import json
import os
import re
import sqlite3
from contextlib import closing
from decimal import Decimal
from pathlib import Path
from urllib.parse import urlencode, parse_qs, urlsplit
from urllib.request import Request, urlopen

from flask import abort, make_response, render_template, request, session

def configured():
    return (os.getenv("PAYMOB_SECRET_KEY","").startswith(("sk_live_", "egy_sk_live_"))
            and os.getenv("PAYMOB_PUBLIC_KEY","").startswith(("pk_live_", "egy_pk_live_"))
            and os.getenv("PAYMOB_CARD_ID","").isdigit()
            and bool(os.getenv("PAYMOB_HMAC") and os.getenv("UC_SECRET_KEY"))
            and bool(re.fullmatch(r"https://[a-zA-Z0-9.-]+", os.getenv("UC_PUBLIC_URL",""))))

def ledger():
    directory = Path.home()/".scent-and-grain"
    directory.mkdir(mode=0o700,exist_ok=True)
    con = sqlite3.connect(directory/"paymob.sqlite3",timeout=15)
    con.row_factory = sqlite3.Row
    con.execute("""CREATE TABLE IF NOT EXISTS attempts(
        ref TEXT PRIMARY KEY, uid INTEGER, quote TEXT, gateway INTEGER UNIQUE,
        state TEXT, checkout_url TEXT, txn INTEGER UNIQUE, receipt INTEGER, created TEXT DEFAULT CURRENT_TIMESTAMP)""")
    return con

def card_page(url,ref,amount):
    secret = parse_qs(urlsplit(url).query)["clientSecret"][0]
    response = make_response(render_template("store.html",page="payment",ref=ref,
        amount=amount,public_key=os.environ["PAYMOB_PUBLIC_KEY"],client_secret=secret,hosted=url))
    response.headers["Cache-Control"]="no-store"
    response.headers["Referrer-Policy"]="strict-origin-when-cross-origin"
    return response

def begin(uid,q,email):
    if not configured():
        raise ValueError("Card payments are unavailable. No payment was taken.")
    base = os.environ["UC_PUBLIC_URL"]
    names = q["recipient"].split(maxsplit=1)
    body = dict(amount=int(Decimal(q["total"])*100),currency="EGP",
        payment_methods=[int(os.environ["PAYMOB_CARD_ID"])],special_reference=q["ref"],
        notification_url=base+"/payments/notify",redirection_url=base+"/payments/return/"+q["ref"],
        billing_data=dict(first_name=names[0],last_name=names[-1],email=email,phone_number=q["phone"],
            street=q["address_line"],city=q["city"],country="EG",postal_code=q["postal_code"] or "NA",
            apartment="NA",floor="NA",building="NA",state=q["city"]))
    with closing(ledger()) as con:
        with con:
            con.execute("BEGIN IMMEDIATE")
            previous = con.execute("SELECT * FROM attempts WHERE uid=? AND state IN ('pending','review')",(uid,)).fetchone()
            if previous:
                original = json.loads(previous["quote"])
                if previous["state"]=="pending" and previous["checkout_url"] and dict(original,ref=q["ref"])==q:
                    return card_page(previous["checkout_url"],previous["ref"],q["total"])
                raise ValueError("A card payment is awaiting confirmation. Check Orders before trying again.")
            con.execute("INSERT INTO attempts(ref,uid,quote,state) VALUES(?,?,?,'pending')",
                        (q["ref"],uid,json.dumps(q)))
        try:
            req = Request("https://accept.paymob.com/v1/intention/",json.dumps(body).encode(),
                {"Content-Type":"application/json","Authorization":"Token "+os.environ["PAYMOB_SECRET_KEY"]})
            with urlopen(req,timeout=12) as response:
                result = json.load(response)
            gateway = int(result["intention_order_id"])
            secret = result["client_secret"]
            if not secret or gateway<=0:
                raise ValueError
            url = "https://eg.checkout.paymob.com/?"+urlencode(dict(publicKey=os.environ["PAYMOB_PUBLIC_KEY"],clientSecret=secret))
            with con:
                con.execute("UPDATE attempts SET gateway=?,checkout_url=? WHERE ref=?",(gateway,url,q["ref"]))
        except (OSError,ValueError,KeyError,TypeError,sqlite3.Error):
            with con:
                con.execute("DELETE FROM attempts WHERE ref=? AND gateway IS NULL",(q["ref"],))
            raise ValueError("Unable to open card checkout. Please try again later.") from None
    return card_page(url,q["ref"],q["total"])

def verify(obj,signature):
    keys = ("amount_cents created_at currency error_occured has_parent_transaction id integration_id "
            "is_3d_secure is_auth is_capture is_refunded is_standalone_payment is_voided order.id "
            "owner pending source_data.pan source_data.sub_type source_data.type success")
    parts = []
    for key in keys.split():
        value = obj
        for part in key.split("."):
            value = value[part]
        parts.append(str(value).lower() if isinstance(value,bool) else str(value))
    digest = hmac.digest(os.environ["PAYMOB_HMAC"].encode(),"".join(parts).encode(),"sha512").hex()
    if not hmac.compare_digest(digest,signature):
        abort(403)

def notify(complete):
    if not configured():
        abort(503)
    if not request.content_length or request.content_length>131072:
        abort(400)
    try:
        payload = request.get_json()
        if payload["type"]!="TRANSACTION":
            abort(400)
        obj = payload["obj"]
        verify(obj,request.args.get("hmac",""))
        gateway = int(obj["order"]["id"])
        txn = int(obj["id"])
        if str(obj["integration_id"])!=os.environ["PAYMOB_CARD_ID"] or obj["currency"]!="EGP":
            abort(403)
    except (KeyError,TypeError,ValueError,OverflowError):
        abort(400)
    with closing(ledger()) as con, con:
        con.execute("BEGIN IMMEDIATE")
        row = con.execute("SELECT * FROM attempts WHERE gateway=?",(gateway,)).fetchone()
        if not row:
            abort(404)
        if row["state"] in ("paid","review") or obj["pending"] is not False:
            return "",204
        q = json.loads(row["quote"])
        if obj["amount_cents"]!=int(Decimal(q["total"])*100):
            abort(400)
        if obj["success"] is False:
            state = "declined" if str((obj.get("data") or {}).get("txn_response_code","")).upper()=="DECLINED" else "failed"
            con.execute("UPDATE attempts SET state=?,checkout_url=NULL WHERE gateway=?",(state,gateway))
            return "",204
        if (obj["success"] is not True or obj["is_standalone_payment"] is not True
                or any(obj[k] is not False for k in ("is_auth","is_refunded","is_voided","error_occured","has_parent_transaction"))
                or obj["source_data"]["type"].lower()!="card"):
            abort(400)
        con.execute("UPDATE attempts SET txn=? WHERE gateway=?",(txn,gateway))
        try:
            oid = complete(row["uid"],q,"PM-"+str(txn))
        except ValueError:
            con.execute("UPDATE attempts SET state='review' WHERE gateway=?",(gateway,))
        else:
            con.execute("UPDATE attempts SET state='paid',checkout_url=NULL,receipt=?,quote=NULL WHERE gateway=?",(oid,gateway))
    return "",204

def status(ref):
    if not configured() or session.get("role")!="customer":
        abort(403)
    with closing(ledger()) as con:
        row = con.execute("SELECT * FROM attempts WHERE ref=? AND uid=?",(ref,session["uid"])).fetchone()
    if not row:
        abort(404)
    return row
