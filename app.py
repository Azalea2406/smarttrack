import os
from pathlib import Path
import pandas as pd
import streamlit as st
from sqlalchemy import create_engine, text

BASE = Path(__file__).parent
engine = create_engine(os.getenv("DATABASE_URL",
    "postgresql://smarttrack:smarttrack@localhost:5432/smarttrack"))
QUERIES = dict(b.split("\n", 1) for b in (BASE / "queries.sql").read_text().split("-- name: ")[1:])
RUNBOOK = (BASE / "runbook.txt").read_text()

def q(sql, **params):
    with engine.connect() as c:
        return pd.read_sql(text(sql), c, params=params)

def run(sql, **params):
    with engine.begin() as c:
        c.execute(text(sql), params)

def diagnose(oid):
    hits = {}
    for name, sql in QUERIES.items():
        df = q(sql)
        if "order_id" in df and (df.order_id == oid).any():
            hits[name] = df[df.order_id == oid]
    return hits

def ai_draft(order, ship, hits):
    # Name and email are deliberately never sent to the model
    facts = (f"Order:\n{order[['order_id','order_date','status','total_amount']].to_csv(index=False)}\n"
             f"Shipment:\n{ship.to_csv(index=False)}\n"
             + "\n".join(f"Failed check: {n}\n{d.to_csv(index=False)}" for n, d in hits.items()))
    system = ("You assist a supply-chain support engineer. Use only the data and runbook given. "
              "Output 'Root cause' (2 lines max, say 'likely' if unproven), then 'Customer email': "
              "polite, jargon-free, no internal codes, starting 'Hi [Name],'. Give only ETAs found in "
              "the runbook, and do not claim an action is already done.")
    import anthropic
    msg = anthropic.Anthropic().messages.create(
        model=os.getenv("LLM_MODEL", "claude-sonnet-5-6"), max_tokens=2000, system=system,
        messages=[{"role": "user", "content": f"{facts}\n\nRunbook:\n{RUNBOOK}"}])
    return "".join(b.text for b in msg.content if b.type == "text")

st.set_page_config(page_title="SmartTrack", layout="wide")
st.title("SmartTrack support console")
console, library = st.tabs(["Investigate an order", "Diagnostic queries"])

with library:
    name = st.selectbox("Query", list(QUERIES))
    st.code(QUERIES[name], language="sql")
    st.dataframe(q(QUERIES[name]), hide_index=True)

with console:
    oid = int(st.number_input("Order ID", min_value=1, value=1006, step=1))
    order = q("SELECT o.*, c.name, c.region FROM orders o JOIN customers c USING (customer_id) "
              "WHERE order_id = :id", id=oid)
    if order.empty:
        st.warning("No order with that ID. Try 1001 to 1013.")
        st.stop()
    ship = q("SELECT * FROM shipments WHERE order_id = :id ORDER BY updated_at DESC", id=oid)
    hits = diagnose(oid)
    left, right = st.columns([3, 2])
    with left:
        st.subheader("Order")
        st.dataframe(order, hide_index=True)
        st.subheader("Shipment and error log")
        if ship.empty:
            st.info("No shipment record exists for this order.")
        else:
            st.dataframe(ship, hide_index=True)
    with right:
        st.subheader("Root cause")
        for check in hits:
            st.error(check)
        if not hits:
            st.success("No diagnostic check flagged this order.")
        for code in ship.error_code.dropna().unique():
            for line in RUNBOOK.splitlines():
                if line.startswith(code):
                    st.write(line)
        if st.button("Draft update with AI"):
            try:
                with st.spinner("Drafting"):
                    st.session_state[f"ai{oid}"] = ai_draft(order, ship, hits)
            except Exception as e:
                st.warning(f"AI draft failed: {e}. Check ANTHROPIC_API_KEY.")
        if f"ai{oid}" in st.session_state:
            st.text_area("Review before sending", st.session_state[f"ai{oid}"], height=320)

    st.subheader("Tickets")
    tickets = q("SELECT * FROM support_tickets WHERE order_id = :id ORDER BY ticket_id", id=oid)
    st.dataframe(tickets, hide_index=True)
    choice = st.selectbox("Ticket", ["New"] + tickets.ticket_id.tolist(), key=f"t{oid}")
    old = {} if choice == "New" else tickets[tickets.ticket_id == choice].iloc[0].to_dict()
    with st.form(f"form{oid}-{choice}"):
        summary = st.text_input("Issue summary", old.get("issue_summary", ""))
        pr, sts = ["LOW", "MEDIUM", "HIGH"], ["OPEN", "IN_PROGRESS", "RESOLVED"]
        priority = st.selectbox("Priority", pr, pr.index(old.get("priority", "MEDIUM")))
        status = st.selectbox("Status", sts, sts.index(old.get("status", "OPEN")))
        notes = st.text_area("Resolution notes", old.get("resolution_notes") or "")
        if st.form_submit_button("Save ticket"):
            if not summary.strip() or (status == "RESOLVED" and not notes.strip()):
                st.error("Add a summary, plus resolution notes if resolving.")
            else:
                vals = dict(o=oid, s=summary, p=priority, st=status, n=notes)
                if choice == "New":
                    run("INSERT INTO support_tickets (order_id,issue_summary,priority,status,resolution_notes) "
                        "VALUES (:o,:s,:p,:st,:n)", **vals)
                else:
                    run("UPDATE support_tickets SET issue_summary=:s, priority=:p, status=:st, "
                        "resolution_notes=:n WHERE ticket_id=:t AND order_id=:o", t=int(choice), **vals)
                st.rerun()
