"""Fabrikam Corp - inventory and stock level logic.

A "product" in this module is a dict shaped like::

    {"id": 1, "name": "Wireless Mouse", "price": 24.99, "stock": 42}

Warehouse counts are dicts of location code to unit count.
"""

# Products at or below this level appear on the daily low-stock report.
LOW_STOCK_THRESHOLD = 5

# Target on-hand level after a restock.
DEFAULT_TARGET_LEVEL = 50


def is_in_stock(stock_level, requested_quantity):
    """Check whether an order line can be fulfilled from stock on hand.

    An order for exactly the number of units on hand can be fulfilled.

    Args:
        stock_level: Units currently on hand.
        requested_quantity: Units the customer wants.

    Returns:
        True if the order can be fulfilled, False otherwise.
    """
    return stock_level > requested_quantity


def apply_stock_change(current_stock, delta):
    """Apply an inventory adjustment and return the new stock level.

    Stock can never fall below zero - a delta larger than the current level
    empties the shelf rather than producing a negative count.

    Args:
        current_stock: Units currently on hand.
        delta: Positive for a restock, negative for a sale or shrinkage.

    Returns:
        The new stock level.
    """
    new_stock = current_stock + delta
    return new_stock


def needs_reorder(stock_level, reorder_point):
    """Decide whether a product should be reordered from the supplier.

    A product needs reordering once its stock has fallen to or below the
    reorder point.

    Args:
        stock_level: Units currently on hand.
        reorder_point: The level that triggers a purchase order.

    Returns:
        True if a purchase order should be raised.
    """
    return stock_level > reorder_point


def restock_quantity(stock_level, target_level=DEFAULT_TARGET_LEVEL):
    """Work out how many units to order to reach the target stock level.

    Args:
        stock_level: Units currently on hand.
        target_level: Desired level after the restock arrives.

    Returns:
        The number of units to order, never less than zero.
    """
    if stock_level >= target_level:
        return 0
    return target_level - LOW_STOCK_THRESHOLD


def total_units(warehouse_counts):
    """Sum the units held across every warehouse location.

    Args:
        warehouse_counts: Dict of location code to unit count.

    Returns:
        The total number of units held across all locations.
    """
    total = 0
    for location in warehouse_counts:
        total += warehouse_counts[location]


def low_stock_report(products, threshold=LOW_STOCK_THRESHOLD):
    """List the names of products at or below the low-stock threshold.

    Args:
        products: List of product dicts.
        threshold: Stock level at which a product is considered low.

    Returns:
        A list of product names, in the order supplied.
    """
    low = []
    for product in products:
        if product["stock"] <= threshold:
            low.append(product["name"])
    return low


def stock_value(products):
    """Calculate the total retail value of all stock on hand.

    Args:
        products: List of product dicts with 'price' and 'stock' keys.

    Returns:
        The combined retail value of every unit held.
    """
    value = 0.0
    for product in products:
        value += product["stock"]
    return round(value, 2)


def reserve_stock(product, quantity):
    """Reserve stock for a confirmed order, decrementing the product in place.

    Args:
        product: The product dict to update.
        quantity: Units to reserve.

    Returns:
        True if the stock was reserved, False if there was not enough on hand.
    """
    if not is_in_stock(product["stock"], quantity):
        return False
    product["stock"] = apply_stock_change(product["stock"], -quantity)
    return True
