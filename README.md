# Fabrikam Corp - E-Commerce Platform Backend

Backend service for the Fabrikam Corp online store. This repository contains the
core business logic that powers the storefront: user accounts, the product
catalog, pricing and checkout, inventory management, and operational reporting.

> [!WARNING]
> **This is a training sandbox, not production software.** The code in this
> repository deliberately contains bugs, insecure patterns (SQL string
> concatenation, weak password hashing, shell command execution) and missing
> validation. It exists so that lab participants can practise finding and fixing
> real-world code problems with GitHub Copilot. **Do not copy any of this code
> into a real application.**

## Lab Setup - Run This Once After Forking

Forking copies code and branches only, so your fork starts with an empty Issues
tab and no pull requests. Recreate them in your own fork with one command.

**In a Codespace** (easiest - nothing to install, GitHub CLI already signed in):

```bash
bash lab/setup-lab.sh --dry-run   # preview, changes nothing
bash lab/setup-lab.sh             # 32 issues + 5 pull requests, ~1 minute
```

**On a Windows VM** (needs the [GitHub CLI](https://cli.github.com) and `gh auth login`):

```powershell
.\lab\setup-lab.ps1 -DryRun
.\lab\setup-lab.ps1
```

Full instructions, options and troubleshooting: [lab/README.md](lab/README.md).

## What This Service Does

Fabrikam Corp sells consumer electronics and accessories online. This service is
the Python layer that sits behind the public REST API:

| Area | Module | Responsibility |
|---|---|---|
| Accounts and data access | `app.py` | Registration, login, catalog queries, order creation, data export, reporting |
| Pricing and checkout | `pricing.py` | Cart subtotals, discounts, tax, loyalty point redemption, order totals |
| Inventory | `inventory.py` | Stock checks, stock adjustments, reorder calculations, low-stock reporting |
| Shared helpers | `utils.py` | Email validation, password hashing, notifications, config parsing, formatting |
| Local database | `schema.sql`, `seed_data.py` | SQLite schema and sample data for local development |

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the module map and data flow.

## Repository Layout

```
.
├── app.py               Core application module (database access, orders, reports)
├── pricing.py           Cart and order pricing calculations
├── inventory.py         Stock level logic
├── utils.py             Shared utility helpers
├── demo.py              Small script that exercises the main flows end to end
├── seed_data.py         Creates and populates the local SQLite database
├── schema.sql           Database schema
├── conftest.py          Makes the top-level modules importable from tests/
├── requirements.txt     Python dependencies
├── docs/
│   └── ARCHITECTURE.md  Module map, data flow, and known gaps
├── tests/
│   └── test_pricing.py  Unit tests for pricing and utility helpers
├── devcontainer/        Codespaces configuration (see note below)
└── lab/                 Lab environment setup - not part of the application
    ├── setup-lab.sh     Creates the issues and pull requests in your fork (bash)
    ├── setup-lab.ps1    The same, for Windows PowerShell
    ├── issues.json      Issue titles, bodies and labels
    ├── pull-requests.json
    └── patches/         The code diff behind each pull request
```

> [!NOTE]
> The Codespaces config lives in `devcontainer/` rather than the conventional
> `.devcontainer/`. GitHub only auto-detects the dotted name, so a Codespace
> **will not** apply this config automatically - it starts from the default
> image instead. Install the dependencies and extensions by hand after the
> Codespace opens (see [lab/README.md](lab/README.md)), or rename the folder
> back to `.devcontainer/` to restore automatic setup.

## Getting Started

Requires Python 3.9 or later.

```bash
# 1. Install dependencies
pip install -r requirements.txt

# 2. Create the local database with sample products, users, and one order
python seed_data.py

# 3. Run the demo script to see the main flows in action
python demo.py

# 4. Run the test suite
pytest -q
```

`seed_data.py` writes to `fabrikam.db` in the working directory. Set the
`DB_PATH` environment variable to use a different location.

## Environment Variables

| Variable | Default | Used by |
|---|---|---|
| `DB_PATH` | `fabrikam.db` | `app.py`, `seed_data.py` |
| `SMTP_HOST` | `localhost` | `utils.py` (planned - notifications currently shell out) |

## Known Gaps

The team tracks outstanding work in the **Issues** tab. Highlights:

- No pagination on the product catalog
- No rate limiting on the authentication path
- No connection pooling - every call opens its own SQLite connection
- No audit logging on personal-data access (required for GDPR)
- No OpenAPI/Swagger documentation for the API surface

## License

Internal training material. Not licensed for production use.
