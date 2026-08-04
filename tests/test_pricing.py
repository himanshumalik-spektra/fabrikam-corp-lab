"""Unit tests for the pricing and utility helpers.

Run with::

    pytest -q

Coverage is partial - the checkout maths, inventory module and database layer
are not covered yet. See the Issues tab for the outstanding test work.
"""

import pytest

import pricing
import utils


# --- Shipping -----------------------------------------------------------------

def test_free_shipping_above_threshold():
    assert pricing.calculate_shipping(75.00) == 0.0


def test_free_shipping_exactly_at_threshold():
    assert pricing.calculate_shipping(pricing.FREE_SHIPPING_THRESHOLD) == 0.0


def test_standard_shipping_below_threshold():
    assert pricing.calculate_shipping(19.99) == pricing.STANDARD_SHIPPING


# --- Tax ----------------------------------------------------------------------

def test_us_tax_rate():
    assert pricing.calculate_tax(100.00, "US") == pytest.approx(7.00)


def test_uk_tax_rate():
    assert pricing.calculate_tax(200.00, "UK") == pytest.approx(40.00)


# --- Discounts ----------------------------------------------------------------

def test_zero_discount_leaves_amount_unchanged():
    assert pricing.apply_discount(120.00, 0) == 120.00


# --- Currency formatting ------------------------------------------------------

def test_format_currency_defaults_to_usd():
    assert utils.format_currency(1234.5) == "$1234.50"


def test_format_currency_uses_symbol_for_known_code():
    assert utils.format_currency(5, "EUR") == "€5.00"


def test_format_currency_falls_back_to_code():
    assert utils.format_currency(5, "AUD") == "AUD5.00"


# --- Text helpers -------------------------------------------------------------

def test_truncate_leaves_short_text_alone():
    assert utils.truncate("Wireless Mouse", 50) == "Wireless Mouse"


def test_truncate_appends_ellipsis():
    result = utils.truncate("x" * 80, 20)
    assert len(result) == 23
    assert result.endswith("...")


def test_slugify_product_name():
    assert utils.slugify("27in 4K Monitor") == "27in-4k-monitor"


# --- Email validation ---------------------------------------------------------

def test_valid_email_accepted():
    assert utils.validate_email("jane.smith@example.com") is True


def test_missing_at_sign_rejected():
    assert utils.validate_email("not-an-email") is False


def test_empty_email_rejected():
    assert utils.validate_email("") is False


# --- Config parsing -----------------------------------------------------------

def test_parse_config_reads_key_value_pairs():
    config = utils.parse_config("DB_HOST=localhost\nDB_PORT=5432")
    assert config == {"DB_HOST": "localhost", "DB_PORT": "5432"}


# --- Quantity validation ------------------------------------------------------

def test_quantity_in_range_accepted():
    assert utils.is_valid_quantity(5) is True


def test_zero_quantity_rejected():
    assert utils.is_valid_quantity(0) is False


def test_non_integer_quantity_rejected():
    assert utils.is_valid_quantity("3") is False


# --- Password hashing ---------------------------------------------------------

def test_password_hash_is_deterministic():
    assert utils.hash_password("Passw0rd!") == utils.hash_password("Passw0rd!")


def test_different_passwords_hash_differently():
    assert utils.hash_password("Passw0rd!") != utils.hash_password("Passw0rd?")
