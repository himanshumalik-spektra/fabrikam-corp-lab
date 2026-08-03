"""Create and populate a local Fabrikam development database.

Usage::

    python seed_data.py

Drops nothing: if the database already exists the script tops up any missing
rows. Set DB_PATH to write the database somewhere other than ./fabrikam.db
"""

import os
import sqlite3
from datetime import datetime, timedelta

from utils import hash_password

DB_PATH = os.environ.get('DB_PATH', 'fabrikam.db')
SCHEMA_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'schema.sql')

PRODUCTS = [
    ("Wireless Mouse", "Ergonomic 2.4GHz wireless mouse with silent clicks", "accessories", 24.99, 120),
    ("Mechanical Keyboard", "Tenkeyless mechanical keyboard, brown switches", "accessories", 89.50, 45),
    ("27in 4K Monitor", "27 inch 4K IPS display with USB-C power delivery", "displays", 349.00, 18),
    ("USB-C Dock", "11-in-1 USB-C docking station with dual HDMI", "accessories", 129.99, 3),
    ("Noise Cancelling Headphones", "Over-ear ANC headphones, 30 hour battery", "audio", 199.00, 27),
    ("Webcam 1080p", "Full HD webcam with dual noise-cancelling microphones", "video", 59.99, 4),
    ("Laptop Stand", "Aluminium adjustable laptop stand", "accessories", 39.95, 62),
    ("Portable SSD 1TB", "1TB USB 3.2 portable solid state drive", "storage", 109.00, 0),
]

USERS = [
    ("jsmith", "jane.smith@example.com", "Passw0rd!"),
    ("mkumar", "manoj.kumar+shop@example.com", "Summer2024"),
    ("aortiz", "ana.ortiz@example.co.uk", "Fabrikam123"),
]


def apply_schema(conn):
    """Run schema.sql against the given connection."""
    with open(SCHEMA_PATH, 'r', encoding='utf-8') as handle:
        conn.executescript(handle.read())


def seed_products(conn):
    """Insert the sample product catalog if it is empty."""
    cursor = conn.cursor()
    cursor.execute("SELECT COUNT(*) FROM products")
    if cursor.fetchone()[0] > 0:
        print("products: already populated, skipping")
        return
    cursor.executemany(
        "INSERT INTO products (name, description, category, price, stock) VALUES (?, ?, ?, ?, ?)",
        PRODUCTS,
    )
    conn.commit()
    print("products: inserted %d rows" % len(PRODUCTS))


def seed_users(conn):
    """Insert the sample customer accounts if they do not already exist."""
    cursor = conn.cursor()
    inserted = 0
    created_at = (datetime.now() - timedelta(days=90)).isoformat()
    for username, email, password in USERS:
        cursor.execute("SELECT COUNT(*) FROM users WHERE username = ?", (username,))
        if cursor.fetchone()[0] > 0:
            continue
        cursor.execute(
            "INSERT INTO users (username, email, password_hash, created_at) VALUES (?, ?, ?, ?)",
            (username, email, hash_password(password), created_at),
        )
        inserted += 1
    conn.commit()
    print("users: inserted %d rows" % inserted)


def seed_orders(conn):
    """Insert one historical order so reports have something to return."""
    cursor = conn.cursor()
    cursor.execute("SELECT COUNT(*) FROM orders")
    if cursor.fetchone()[0] > 0:
        print("orders: already populated, skipping")
        return
    order_id = 1001
    created_at = (datetime.now() - timedelta(days=7)).isoformat()
    cursor.execute(
        "INSERT INTO orders (id, user_id, total, created_at) VALUES (?, ?, ?, ?)",
        (order_id, 1, 114.49, created_at),
    )
    cursor.executemany(
        "INSERT INTO order_items (order_id, product_id, quantity) VALUES (?, ?, ?)",
        [(order_id, 1, 1), (order_id, 7, 1), (order_id, 6, 1)],
    )
    conn.commit()
    print("orders: inserted 1 row with 3 items")


def main():
    """Create the database and load the sample data."""
    conn = sqlite3.connect(DB_PATH)
    try:
        apply_schema(conn)
        seed_products(conn)
        seed_users(conn)
        seed_orders(conn)
    finally:
        conn.close()
    print("Database ready at %s" % os.path.abspath(DB_PATH))


if __name__ == '__main__':
    main()
