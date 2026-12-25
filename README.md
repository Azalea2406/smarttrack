# SmartTrack
Order and shipment support console: PostgreSQL, Python, Streamlit and an LLM assistant.

## Run it (needs Python and Docker)
```bash
docker run -d --name smarttrack-db -p 5432:5432 -e POSTGRES_USER=smarttrack \
  -e POSTGRES_PASSWORD=smarttrack -e POSTGRES_DB=smarttrack postgres:16
# wait a few seconds, then load the data
docker exec -i smarttrack-db psql -U smarttrack -d smarttrack < schema.sql
pip install -r requirements.txt
export ANTHROPIC_API_KEY=your-key   # only needed for the AI button
streamlit run app.py
```
Commands are for macOS/Linux. In Windows PowerShell, use `Get-Content schema.sql | docker exec -i ...`
and `$env:ANTHROPIC_API_KEY="your-key"`, with each docker command on one line.

## Demo (2 minutes)
1. Order 1006: delivered in our system, carrier reports a bad address. Show the flag, AI draft and ticket.
2. Order 1001: paid, never shipped.
3. Queries tab, "Regional delay spike": APAC customs holds point to a systemic issue, not three separate ones.

## Be ready to explain
- Why `LEFT JOIN ... IS NULL` finds missing shipments.
- Why duplicates use a self-join: `GROUP BY customer, amount` alone ignores the 5-minute window.
- Why the AI gets no name or email, and why a person reviews every draft.
- What you would add next: authentication, ticket history, tests, carrier API sync.

## Run it in GitHub Codespaces (nothing to install)
On the repository page choose **Code → Codespaces → Create codespace on main**.
The database loads and the app starts on port 8501. For the AI button, add a Codespaces secret
named `ANTHROPIC_API_KEY`.
