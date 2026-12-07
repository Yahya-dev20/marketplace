#!/usr/bin/env python3
"""Seed fictional marketplace data through the public HTTP API.

Run against a local deployment with DEMO_SELLER_PASSWORD in the environment.
Existing demo records are reused, so rerunning the script does not duplicate them.
"""

import json
import os
import sys
from urllib.error import HTTPError
from urllib.request import Request, urlopen


BASE_URL = os.environ.get("MARKETPLACE_URL", "http://127.0.0.1:18080").rstrip("/")
PASSWORD = os.environ.get("DEMO_SELLER_PASSWORD")

SELLERS = (
    ("Amira Démo", "amira.demo@example.test", "Atelier Atlas Démo"),
    ("Youssef Démo", "youssef.demo@example.test", "Maison Oasis Démo"),
)

PRODUCTS = (
    ("Carnet en lin", "Un carnet souple pour les idées du quotidien.", "Papeterie", 79.00, 24, "carnet-lin.png", 0),
    ("Stylo cuivre", "Un stylo élégant pour accompagner votre carnet.", "Papeterie", 49.00, 31, "stylo-cuivre.png", 0),
    ("Gourde sauge", "Une gourde réutilisable pour vos sorties.", "Accessoires", 129.00, 18, "gourde-sauge.png", 0),
    ("Mug sable", "Un mug aux tons doux pour la pause café.", "Maison", 89.00, 20, "mug-sable.png", 1),
    ("Lampe argile", "Une lumière chaleureuse pour le bureau ou le salon.", "Maison", 249.00, 12, "lampe-argile.png", 1),
    ("Tapis liège", "Un tapis naturel pour une touche de confort.", "Maison", 199.00, 9, "tapis-liege.png", 1),
)


def api(method, path, body=None, token=None):
    headers = {"Accept": "application/json"}
    data = None
    if body is not None:
        headers["Content-Type"] = "application/json"
        data = json.dumps(body, ensure_ascii=False).encode("utf-8")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    request = Request(BASE_URL + path, data=data, headers=headers, method=method)
    try:
        with urlopen(request, timeout=20) as response:
            content = response.read()
            return json.loads(content) if content else None
    except HTTPError as error:
        detail = error.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"{method} {path}: HTTP {error.code}: {detail[:300]}") from error


def main():
    if not PASSWORD or len(PASSWORD) < 12:
        raise RuntimeError("Set DEMO_SELLER_PASSWORD to a password of at least 12 characters")

    users = api("GET", "/api/users")
    customer = next((user for user in users if user["email"] == "customer.demo@example.test"), None)
    demo_slot_free = not any(user["id"] == 1 for user in users)
    if customer is None and demo_slot_free:
        customer = api("POST", "/api/users", {
            "name": "Client Démo", "email": "customer.demo@example.test", "role": "CUSTOMER"
        })
    if customer is None or customer["id"] != 1:
        print("Demo cart and order skipped: frontend user ID 1 belongs to an existing account", file=sys.stderr)

    shops = api("GET", "/api/catalog/shops")
    seller_shops = []
    for name, email, shop_name in SELLERS:
        existing = next((user for user in users if user["email"] == email), None)
        endpoint = "login" if existing else "register"
        payload = {"email": email, "password": PASSWORD}
        if not existing:
            payload["name"] = name
        session = api("POST", f"/api/users/seller-auth/{endpoint}", payload)
        seller_id = session["seller"]["id"]
        shop = next((item for item in shops if item["name"] == shop_name and item["sellerId"] == seller_id), None)
        if shop is None:
            shop = api("POST", "/api/catalog/shops", {"name": shop_name, "sellerId": seller_id}, session["token"])
        seller_shops.append((shop, session["token"]))

    categories = {item["name"]: item for item in api("GET", "/api/catalog/categories")}
    for name in ("Papeterie", "Maison", "Accessoires"):
        if name not in categories:
            categories[name] = api("POST", "/api/catalog/categories", {"name": name})

    products = api("GET", "/api/catalog/products")
    product_ids = {}
    for name, description, category, price, stock, image, seller_index in PRODUCTS:
        shop, token = seller_shops[seller_index]
        product = next((item for item in products if item["name"] == name and item["shop"]["id"] == shop["id"]), None)
        if product is None:
            product = api("POST", "/api/catalog/products", {
                "name": name,
                "description": description,
                "price": price,
                "stock": stock,
                "shopId": shop["id"],
                "categoryId": categories[category]["id"],
                "imageUrl": f"/products/{image}",
            }, token)
        product_ids[name] = product["id"]

    orders = api("GET", "/api/orders/users/1") if customer and customer["id"] == 1 else []
    if customer and customer["id"] == 1 and not orders:
        cart = api("GET", "/api/carts/1")
        if cart["items"]:
            print("Demo order skipped: customer cart already contains items", file=sys.stderr)
        else:
            for name in ("Carnet en lin", "Mug sable"):
                api("POST", "/api/carts/1/items", {"productId": product_ids[name], "quantity": 1})
            order = api("POST", "/api/orders/checkout/1")
            api("POST", f"/api/orders/{order['id']}/payment", {"success": True})
            api("PUT", f"/api/orders/{order['id']}/ship")
            api("DELETE", "/api/carts/1")
            api("POST", "/api/carts/1/items", {"productId": product_ids["Gourde sauge"], "quantity": 1})

    print(f"Demo ready: {len(seller_shops)} shops, "
          f"{len(api('GET', '/api/catalog/categories'))} categories, "
          f"{len(api('GET', '/api/catalog/products'))} products, "
          f"{len(orders)} demo orders")


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, OSError) as error:
        print(f"Seed failed: {error}", file=sys.stderr)
        sys.exit(1)
