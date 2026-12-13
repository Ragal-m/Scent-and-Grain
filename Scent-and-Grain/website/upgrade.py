import re
from pathlib import Path

def upgrade(connection):
    ddl = (Path(__file__).resolve().parents[1] / "database_DDL.sql").read_text(encoding="utf8")
    checks = re.findall(r"^ALTER TABLE (\w+) ADD CONSTRAINT (\w+) CHECK \((.*)\);$", ddl, re.M)
    with connection.cursor() as c:
        c.execute("SELECT DATABASE() AS db")
        if c.fetchone()["db"] != "scent_and_grain":
            raise RuntimeError("Select the scent_and_grain database before upgrading.")
        c.execute("""SELECT tc.table_name AS tbl, tc.constraint_name AS key_name, cc.check_clause AS rule_text
            FROM information_schema.table_constraints tc JOIN information_schema.check_constraints cc
            USING(constraint_schema,constraint_name)
            WHERE tc.constraint_schema=DATABASE() AND tc.constraint_type='CHECK'""")
        rules = c.fetchall()
        names = {r["key_name"] for r in rules}
        legacy = {}
        for table, key, rule in checks:
            if key not in names:
                c.execute(f"SELECT 1 FROM {table} WHERE NOT ({rule}) LIMIT 1")
                if c.fetchone():
                    legacy[key] = rule.removeprefix("CHAR_LENGTH(").split(")")[0].split()[0]
                    print(f"Preserving existing {table} values. Enforcing {key} on new and edited values.")
        for table in ("admin","product","promo_code"):
            c.execute(f"SHOW COLUMNS FROM {table} LIKE 'removed_at'")
            if not c.fetchone():
                c.execute(f"ALTER TABLE {table} ADD COLUMN removed_at DATETIME NULL")
        for rule in rules:
            if rule["tbl"]=="customer_order" and "fulfillment_status" in rule["rule_text"] and "Cancelled" not in rule["rule_text"]:
                key = rule["key_name"].replace("`","``")
                c.execute(f"""ALTER TABLE customer_order DROP CHECK `{key}`,
                    ADD CONSTRAINT order_stages CHECK
                    (CAST(fulfillment_status AS BINARY) IN ('Processing','Shipped','Delivered','Cancelled'))""")
        for table, key, rule in checks:
            for event in ("INSERT","UPDATE"):
                name = f"validate_{key}_{event.lower()}"
                c.execute(f"DROP TRIGGER IF EXISTS {name}")
                if key in legacy:
                    field = legacy[key]
                    validation = re.sub(rf"\b{field}\b", f"NEW.{field}", rule)
                    changed = f"NOT (NEW.{field} <=> OLD.{field}) AND " if event=="UPDATE" else ""
                    c.execute(f"""CREATE TRIGGER {name} BEFORE {event} ON {table} FOR EACH ROW
                        BEGIN
                            IF {changed}NOT ({validation}) THEN
                                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Invalid {field}';
                            END IF;
                        END""")
            if key not in names and key not in legacy:
                c.execute(f"ALTER TABLE {table} ADD CONSTRAINT {key} CHECK ({rule})")
        c.execute("SHOW COLUMNS FROM customer_order LIKE 'shipping_fee'")
        if not c.fetchone():
            c.execute("ALTER TABLE customer_order ADD COLUMN shipping_fee DECIMAL(12,2) NOT NULL DEFAULT 0 CHECK (shipping_fee >= 0)")
        for kind, name in [("TRIGGER","customer_promo_limit"),("PROCEDURE","cancel_order"),("PROCEDURE","checkout")]:
            start = f"CREATE {kind} {name}"
            definition = ddl[ddl.index(start):].split("$$",1)[0]
            c.execute(f"DROP {kind} IF EXISTS {name}")
            c.execute(definition)
    print("Shipping and order controls are ready. Existing orders retain their original totals.")

