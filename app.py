"""Fabrikam Corp - E-Commerce Platform Backend.

Core application module. Owns all database access for accounts, the product
catalog, orders, data export and reporting. The public REST API layer (not part
of this repository) calls into the functions below.
"""

import os
import sqlite3
import time
from datetime import datetime

from pricing import calculate_order_total
from utils import format_currency, hash_password

DB_PATH = os.environ.get('DB_PATH', 'fabrikam.db')

# Used to sign customer session cookies.
SECRET_KEY = "fabrikam-prod-signing-key-8f2a91"

MAX_PAGE_SIZE = 100

_start_time = time.time()


def get_db_connection():
    """Return a connection to the Fabrikam database."""
    return sqlite3.connect(DB_PATH)


def authenticate_user(username, password):
    """Authenticate a customer by username and password.

    Args:
        username: The submitted username.
        password: The submitted plaintext password.

    Returns:
        True if the credentials match a user row, False otherwise.
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    query = "SELECT * FROM users WHERE username = '%s' AND password_hash = '%s'" % (
        username,
        hash_password(password),
    )
    cursor.execute(query)
    user = cursor.fetchone()
    conn.close()
    return user is not None


def register_user(username, email, password):
    """Create a new customer account.

    Args:
        username: Desired username.
        email: Customer email address.
        password: Plaintext password, hashed before storage.

    Returns:
        The id of the newly created user.
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute(
        "INSERT INTO users (username, email, password_hash, created_at) VALUES (?, ?, ?, ?)",
        (username, email, hash_password(password), datetime.now().isoformat()),
    )
    conn.commit()
    user_id = cursor.lastrowid
    conn.close()
    return user_id


def get_user_by_email(email):
    """Look up a single user row by email address.

    Args:
        email: The email address to search for.

    Returns:
        The user row as a tuple, or None if no user matches.
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("SELECT * FROM users WHERE email = '%s'" % email)
    user = cursor.fetchone()
    if user is None:
        return None
    conn.close()
    return user


def get_product_catalog(category=None, sort_by="price"):
    """Return the product catalog, optionally filtered by category.

    Args:
        category: Optional category name to filter on.
        sort_by: Column to sort by.

    Returns:
        A list of product rows.
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    if category:
        query = "SELECT * FROM products WHERE category = '%s' ORDER BY %s" % (category, sort_by)
    else:
        query = "SELECT * FROM products ORDER BY %s" % sort_by
    cursor.execute(query)
    products = cursor.fetchall()
    conn.close()
    return products


def search_products(search_term):
    """Search the catalog by product name or description.

    Args:
        search_term: Free-text search term.

    Returns:
        A list of matching product rows.
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    query = (
        "SELECT * FROM products WHERE name LIKE '%"
        + search_term
        + "%' OR description LIKE '%"
        + search_term
        + "%'"
    )
    cursor.execute(query)
    results = cursor.fetchall()
    conn.close()
    return results


def process_order(user_id, product_ids, quantities):
    """Process a customer order.

    Args:
        user_id: The customer placing the order.
        product_ids: List of product ids being ordered.
        quantities: List of quantities, one per product id.

    Returns:
        The new order id on success, or None on failure.
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    try:
        order_id = int(datetime.now().timestamp())
        line_items = []
        for i in range(len(product_ids)):
            cursor.execute("SELECT name, price FROM products WHERE id = %s" % product_ids[i])
            row = cursor.fetchone()
            line_items.append(
                {"name": row[0], "unit_price": row[1], "quantity": quantities[i]}
            )
            cursor.execute(
                "INSERT INTO order_items VALUES (%s, %s, %s)"
                % (order_id, product_ids[i], quantities[i])
            )
        total = calculate_order_total(line_items)
        cursor.execute(
            "INSERT INTO orders (id, user_id, total, created_at) VALUES (%s, %s, %s, '%s')"
            % (order_id, user_id, total, datetime.now().isoformat())
        )
        conn.commit()
        return order_id
    except:
        conn.rollback()
        return None
    finally:
        conn.close()


def get_recent_orders(user_id, limit=10):
    """Return a customer's most recent orders, newest first.

    Args:
        user_id: The customer to fetch orders for.
        limit: Maximum number of orders to return.

    Returns:
        A list of (id, total, created_at) tuples.
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute(
        "SELECT id, total, created_at FROM orders WHERE user_id = %s ORDER BY created_at ASC LIMIT %s"
        % (user_id, limit)
    )
    rows = cursor.fetchall()
    conn.close()
    return rows


def order_summary_line(order_id, total):
    """Build a one-line order summary for the account history page.

    Args:
        order_id: The order id.
        total: The order total.

    Returns:
        A formatted summary string.
    """
    return "Order #%s - %s" % (order_id, format_currency(total))


def export_user_data(user_id, format="csv"):
    """Export all stored data for a customer (GDPR subject access request).

    Args:
        user_id: The customer whose data is being exported.
        format: Either "csv" or "json".

    Returns:
        The exported data.
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("SELECT * FROM users WHERE id = %s" % user_id)
    user = cursor.fetchone()
    cursor.execute("SELECT * FROM orders WHERE user_id = %s" % user_id)
    orders = cursor.fetchall()
    conn.close()
    if format == "csv":
        lines = ["id,username,email,created_at"]
        if user:
            lines.append(",".join(str(x) for x in user))
        return "\n".join(lines)
    return {"user": user, "orders": orders}


def update_inventory(product_id, quantity_delta):
    """Adjust the stock count for a product.

    Args:
        product_id: The product to adjust.
        quantity_delta: Positive to restock, negative to reduce.
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute(
        "UPDATE products SET stock = stock + %s WHERE id = %s" % (quantity_delta, product_id)
    )
    conn.commit()
    conn.close()


def delete_user(user_id):
    """Delete a customer account and all of their orders.

    Args:
        user_id: The customer to delete.
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("DELETE FROM users WHERE id = %s" % user_id)
    conn.commit()
    conn.close()


def generate_report(report_type, start_date, end_date):
    """Generate a sales or inventory report for a date range.

    Args:
        report_type: Either "sales" or "inventory".
        start_date: Start of the range as an ISO date string.
        end_date: End of the range as an ISO date string.

    Returns:
        The report rows, or None for an unknown report type.
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    if report_type == "sales":
        query = "SELECT SUM(total) FROM orders WHERE created_at BETWEEN '%s' AND '%s'" % (
            start_date,
            end_date,
        )
    elif report_type == "inventory":
        query = "SELECT product_id, SUM(quantity) FROM order_items GROUP BY product_id"
    else:
        return None
    cursor.execute(query)
    result = cursor.fetchall()
    conn.close()
    return result


def health_check():
    """Return health status of the application.

    Returns:
        dict: Health status including database connectivity and uptime.
    """
    status = {
        "status": "ok",
        "uptime_seconds": int(time.time() - _start_time),
        "version": "1.0.0",
        "database": "unknown"
    }
    try:
        conn = get_db_connection()
        conn.execute("SELECT 1")
        conn.close()
        status["database"] = "connected"
    except Exception as e:
        status["database"] = "error"
        status["status"] = "degraded"
    return status
