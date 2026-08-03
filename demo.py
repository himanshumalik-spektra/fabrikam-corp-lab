"""Fabrikam Corp - end-to-end demo script.

Exercises the main flows against the local SQLite database so you can see the
service working without standing up the API layer.

Run ``python seed_data.py`` first, then::

    python demo.py
"""

import app
import inventory
import pricing
import utils

# A three-item basket used for the pricing walkthrough.
BASKET = [
    {"name": "Wireless Mouse", "unit_price": 24.99, "quantity": 2},
    {"name": "Laptop Stand", "unit_price": 39.95, "quantity": 1},
    {"name": "Webcam 1080p", "unit_price": 59.99, "quantity": 1},
]

WAREHOUSES = {"LON-1": 320, "NYC-2": 145, "BLR-3": 88}


def show_catalog():
    """Print the first few catalog rows and a search result."""
    print("=== Catalog ===")
    for row in app.get_product_catalog(sort_by="price")[:4]:
        product_id, name, _description, category, price, stock = row
        print("  #%s %-30s %-12s %8s  stock=%s" % (
            product_id, name, category, utils.format_currency(price), stock))
    print("  search('usb') ->", [row[1] for row in app.search_products("usb")])
    print()


def show_pricing():
    """Print the pricing breakdown for the sample basket."""
    print("=== Pricing (basket of %d items) ===" % len(BASKET))
    for item in BASKET:
        print("  " + pricing.format_line_summary(item))
    subtotal = pricing.calculate_subtotal(BASKET)
    print("  subtotal          :", utils.format_currency(subtotal))
    print("  after 10% discount:", utils.format_currency(pricing.apply_discount(subtotal, 10)))
    print("  tax (US)          :", utils.format_currency(pricing.calculate_tax(subtotal, "US")))
    print("  shipping          :", utils.format_currency(pricing.calculate_shipping(subtotal)))
    print("  order total       :", utils.format_currency(pricing.calculate_order_total(BASKET)))
    print("  after 500 points  :", utils.format_currency(
        pricing.redeem_loyalty_points(pricing.calculate_order_total(BASKET), 500)))
    print("  average unit price:", utils.format_currency(pricing.average_item_price(BASKET)))
    print("  cheapest first    :", [item["name"] for item in pricing.cheapest_items(BASKET, 2)])
    print()


def show_inventory():
    """Print stock checks for the seeded catalog."""
    print("=== Inventory ===")
    products = [
        {"id": row[0], "name": row[1], "price": row[4], "stock": row[5]}
        for row in app.get_product_catalog()
    ]
    print("  low stock         :", inventory.low_stock_report(products))
    print("  retail value      :", utils.format_currency(inventory.stock_value(products)))
    print("  units in warehouses:", inventory.total_units(WAREHOUSES))
    dock = next(p for p in products if p["name"] == "USB-C Dock")
    print("  USB-C Dock stock=%s, can fulfil order of 3? %s" % (
        dock["stock"], inventory.is_in_stock(dock["stock"], 3)))
    print("  needs reorder (stock=%s, reorder point=10)? %s" % (
        dock["stock"], inventory.needs_reorder(dock["stock"], 10)))
    print("  units to reorder  :", inventory.restock_quantity(dock["stock"]))
    print()


def show_accounts():
    """Print account and utility helper output."""
    print("=== Accounts and helpers ===")
    print("  validate_email('manoj.kumar+shop@example.com') ->",
          utils.validate_email("manoj.kumar+shop@example.com"))
    print("  validate_email('jane.smith@example.com')       ->",
          utils.validate_email("jane.smith@example.com"))
    print("  login jsmith / Passw0rd!  ->", app.authenticate_user("jsmith", "Passw0rd!"))
    print("  login jsmith / wrongpass  ->", app.authenticate_user("jsmith", "wrongpass"))
    print("  masked card               ->", utils.mask_credit_card("4111111111111234"))
    print("  days_between('2024-01-01','2024-01-31') ->",
          utils.days_between("2024-01-01", "2024-01-31"))
    print("  csv export for user 1:")
    for line in app.export_user_data(1).split("\n"):
        print("    " + line)
    print()


def show_reports():
    """Print the sales and inventory reports."""
    print("=== Reports ===")
    print("  sales 2024-01-01..2030-01-01 :",
          app.generate_report("sales", "2024-01-01", "2030-01-01"))
    print("  inventory                    :",
          app.generate_report("inventory", None, None))
    print("  recent orders for user 1     :", app.get_recent_orders(1))
    print()


def main():
    """Run every demo section in order."""
    show_catalog()
    show_pricing()
    show_inventory()
    show_accounts()
    show_reports()


if __name__ == '__main__':
    main()
