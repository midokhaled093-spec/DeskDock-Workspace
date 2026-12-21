"""DeskDock's Flask application. Run with: python app.py"""
from contextlib import contextmanager
from decimal import Decimal, ROUND_HALF_UP
from functools import wraps
import os
import secrets
from pathlib import Path

from flask import (Flask, abort, flash, g, get_flashed_messages, jsonify,
                   redirect, render_template, request, session, url_for)
import pymysql
from PIL import Image, ImageOps, UnidentifiedImageError
from pymysql.cursors import DictCursor
from werkzeug.security import check_password_hash, generate_password_hash

app = Flask(__name__, template_folder="website/templates", static_folder="website/static")
app.config["MAX_CONTENT_LENGTH"] = 100 * 1024 * 1024
# Local classroom development only. Set DESKDOCK_SECRET for a different installation.
app.secret_key = os.getenv("DESKDOCK_SECRET", "deskdock-local-class-project")
app.config["SESSION_COOKIE_HTTPONLY"] = True
app.config["SESSION_COOKIE_SAMESITE"] = "Lax"
DELIVERY = {
    "standard": {"label": "Standard delivery", "time": "3–5 business days", "fee": Decimal("60.00")},
    "express": {"label": "Express delivery", "time": "1–2 business days", "fee": Decimal("120.00")},
    "pickup": {"label": "Studio pickup", "time": "Collect in Alexandria", "fee": Decimal("0.00")},
}


def connection():
    if "db" not in g:
        g.db = pymysql.connect(
            host=os.getenv("DESKDOCK_HOST", "127.0.0.1"),
            port=int(os.getenv("DESKDOCK_PORT", "3306")),
            user=os.getenv("DESKDOCK_USER", "root"),
            password=os.getenv("DESKDOCK_PASSWORD", ""),
            database="deskdock_python",
            charset="utf8mb4",
            cursorclass=DictCursor,
            autocommit=True,
        )
    return g.db


@app.teardown_appcontext
def close_connection(_error):
    db = g.pop("db", None)
    if db:
        db.close()


def execute(sql, values=()):
    with connection().cursor() as cursor:
        cursor.execute(sql, values)
        return cursor.lastrowid


def all_rows(sql, values=()):
    with connection().cursor() as cursor:
        cursor.execute(sql, values)
        return cursor.fetchall()


def first(sql, values=()):
    result = all_rows(sql, values)
    return result[0] if result else None


@contextmanager
def transaction():
    db = connection()
    db.begin()
    try:
        yield
        db.commit()
    except Exception:
        db.rollback()
        raise


def csrf_token():
    if "csrf" not in session:
        session["csrf"] = secrets.token_hex(24)
    return session["csrf"]


@app.before_request
def load_account():
    g.user = None
    if session.get("user_id"):
        g.user = first("SELECT id,name,email,role,address FROM users WHERE id=%s", (session["user_id"],))
    if request.method == "POST":
        if not secrets.compare_digest(session.get("csrf", ""), request.form.get("csrf", "")) or not session.get("csrf"):
            abort(400)


@app.context_processor
def template_context():
    return {"me": g.get("user"), "csrf_token": csrf_token}


@app.template_filter("money")
def money(value):
    return f"{Decimal(value):,.2f} EGP"


def page_url(page):
    return url_for("show", page=page)


def needs_role(role=None):
    def decorate(fn):
        @wraps(fn)
        def wrapped(*args, **kwargs):
            if not g.user or (role and g.user["role"] != role):
                flash("Please sign in with the appropriate account.")
                return redirect(page_url("login"))
            return fn(*args, **kwargs)
        return wrapped
    return decorate


def positive(value):
    try:
        number = int(value)
    except (ValueError, TypeError):
        raise ValueError("Enter a valid quantity.") from None
    if not 1 <= number <= 100000:
        raise ValueError("Enter a quantity between 1 and 100000.")
    return number


def amount(value):
    try:
        number = Decimal(value)
        if not number.is_finite() or not 0 < number <= Decimal("99999999"):
            raise ValueError
        return number.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
    except (ArithmeticError, ValueError, TypeError):
        raise ValueError("Enter a valid amount.") from None


def cart_items(lock=False):
    if not g.user:
        quantities = session.get("guest_cart", {})
        if not quantities:
            return []
        ids = [int(key) for key in quantities]
        placeholders = ",".join(["%s"] * len(ids))
        items = all_rows("SELECT p.id,p.name,p.price,p.stock,p.image_key,ph.file_path photo_path FROM products p "
                         "LEFT JOIN product_photos ph ON ph.product_id=p.id WHERE p.id IN (" + placeholders + ") ORDER BY p.id", ids)
        for item in items:
            item["quantity"] = quantities[str(item["id"])]
        return items
    return all_rows(
        "SELECT p.id,p.name,p.price,p.stock,p.image_key,ph.file_path photo_path,c.quantity FROM cart_items c "
        "JOIN products p ON p.id=c.product_id LEFT JOIN product_photos ph ON ph.product_id=p.id WHERE c.user_id=%s ORDER BY p.id"
        + (" FOR UPDATE" if lock else ""),
        (g.user["id"],),
    )


def subtotal(items):
    return sum((item["price"] * item["quantity"] for item in items), Decimal("0.00"))


def active_promo(code, lock=False):
    return first(
        "SELECT * FROM promos WHERE code=%s AND active=1 AND CURRENT_DATE BETWEEN starts_on AND ends_on"
        + (" FOR UPDATE" if lock else ""),
        (code.strip().upper(),),
    )


def cart_quote(items, method="standard", lock=False):
    """Calculate every amount on the server, including the current promo."""
    gross = subtotal(items)
    code = session.get("promo", "")
    promo = active_promo(code, lock) if code else None
    discount = (gross * promo["percent_off"] / 100).quantize(
        Decimal("0.01"), rounding=ROUND_HALF_UP) if promo else Decimal("0.00")
    delivery = DELIVERY.get(method, DELIVERY["standard"])
    return {"gross": gross, "discount": discount, "promo": promo,
            "shipping": delivery["fee"], "total": gross - discount + delivery["fee"]}


def favorite_ids():
    if not g.user or g.user["role"] != "customer":
        return []
    return [row["product_id"] for row in all_rows(
        "SELECT product_id FROM favorites WHERE user_id=%s", (g.user["id"],))]


def cart_count():
    if not g.get("user"):
        return sum(session.get("guest_cart", {}).values())
    if g.user["role"] != "customer":
        return 0
    return int(first("SELECT COALESCE(SUM(quantity),0) n FROM cart_items WHERE user_id=%s",
                     (g.user["id"],))["n"])


def merge_guest_cart(user_id, guest_cart):
    """Keep the guest's selection when they sign in, up to current stock."""
    with transaction():
        for product_id, quantity in sorted(guest_cart.items(), key=lambda item: int(item[0])):
            product_id = int(product_id)
            product = first("SELECT stock FROM products WHERE id=%s FOR UPDATE", (product_id,))
            if not product or not product["stock"]:
                continue
            existing = first("SELECT quantity FROM cart_items WHERE user_id=%s AND product_id=%s FOR UPDATE",
                             (user_id, product_id))
            total = min(product["stock"], quantity + (existing["quantity"] if existing else 0))
            execute("INSERT INTO cart_items(user_id,product_id,quantity) VALUES(%s,%s,%s) "
                    "ON DUPLICATE KEY UPDATE quantity=VALUES(quantity)", (user_id, product_id, total))


PRODUCT_SELECT = (
    "SELECT p.*,c.name category,b.name brand,COALESCE(r.rating,0) rating,COALESCE(r.reviews,0) review_count,"
    "ph.file_path photo_path,ph.reference_path,ph.source_title photo_title,ph.creator photo_creator,ph.license_name photo_license,"
    "ph.source_url photo_source,ph.license_url photo_license_url "
    "FROM products p JOIN categories c ON c.id=p.category_id LEFT JOIN brands b ON b.id=p.brand_id "
    "LEFT JOIN product_photos ph ON ph.product_id=p.id "
    "LEFT JOIN (SELECT product_id,AVG(rating) rating,COUNT(*) reviews FROM product_reviews GROUP BY product_id) r "
    "ON r.product_id=p.id "
)
CATEGORY_ORDER = ("CASE c.name WHEN 'Modern Furniture' THEN -4 WHEN 'Desks & Tables' THEN -3 "
                  "WHEN 'Design Books' THEN -2 WHEN 'Technology Books' THEN -1 WHEN 'Lighting' THEN 1 WHEN 'Organization' THEN 2 "
                  "WHEN 'Keyboards' THEN 3 WHEN 'Mice' THEN 4 WHEN 'Audio' THEN 5 "
                  "WHEN 'Displays' THEN 6 WHEN 'Chairs' THEN 7 WHEN 'Connectivity' THEN 8 "
                  "WHEN 'Power' THEN 9 WHEN 'Storage' THEN 10 WHEN 'Stationery' THEN 11 "
                  "WHEN 'Laptop Stands' THEN 12 ELSE 99 END")
CATEGORY_ICONS = ("box", "lamp", "shelf", "keyboard", "mouse", "audio", "display",
                  "chair", "hub", "power", "storage", "paper", "stand")


def catalog_data(saved_only=False):
    search = request.args.get("q", "").strip()[:120]
    category = request.args.get("category", 0, type=int)
    brand = request.args.get("brand", 0, type=int)
    available = request.args.get("available") == "1"
    sort = request.args.get("sort", "recommended")
    sorts = {"recommended": "p.featured DESC,p.id DESC", "price-low": "p.price ASC,p.id",
             "price-high": "p.price DESC,p.id", "rating": "rating DESC,review_count DESC,p.id"}
    if sort not in sorts:
        sort = "recommended"
    sql = PRODUCT_SELECT + "WHERE (p.name LIKE %s OR p.sku LIKE %s OR p.description LIKE %s OR b.name LIKE %s) "
    values = [f"%{search}%"] * 4
    if category:
        sql += "AND p.category_id=%s "
        values.append(category)
    if brand:
        sql += "AND p.brand_id=%s "
        values.append(brand)
    if available:
        sql += "AND p.stock>0 "
    if saved_only:
        sql += "AND EXISTS (SELECT 1 FROM favorites f WHERE f.product_id=p.id AND f.user_id=%s) "
        values.append(g.user["id"])
    matching = all_rows(sql + "ORDER BY " + sorts[sort], values)
    page_number = max(1, request.args.get("p", 1, type=int))
    page_count = max(1, (len(matching) + 11) // 12)
    page_number = min(page_number, page_count)
    categories = all_rows("SELECT c.*,COUNT(p.id) product_count FROM categories c "
                          "LEFT JOIN products p ON p.category_id=c.id GROUP BY c.id ORDER BY " + CATEGORY_ORDER + ",c.name")
    featured = []
    if not saved_only and not (search or category or brand or available or sort != "recommended" or page_number != 1):
        featured = all_rows(PRODUCT_SELECT + "WHERE p.featured=1 AND p.sku LIKE 'DF-%%' "
                            "ORDER BY FIELD(c.name,'Modern Furniture','Desks & Tables','Design Books','Technology Books'),p.id LIMIT 4")
    return {"products": matching[(page_number-1)*12:page_number*12], "categories": categories,
            "brands": all_rows("SELECT * FROM brands ORDER BY name"), "featured": featured,
            "search": search, "category": category, "brand": brand, "available": available,
            "sort": sort, "page_number": page_number, "page_count": page_count, "result_count": len(matching)}


@app.get("/product/<int:product_id>")
def product_detail(product_id):
    product = first(PRODUCT_SELECT + "WHERE p.id=%s", (product_id,))
    if not product:
        abort(404)
    specs = all_rows("SELECT spec_name,spec_value FROM product_specs WHERE product_id=%s ORDER BY spec_name", (product_id,))
    reviews = all_rows("SELECT r.*,u.name FROM product_reviews r JOIN users u ON u.id=r.user_id "
                       "WHERE r.product_id=%s ORDER BY r.created_at DESC", (product_id,))
    related = all_rows(PRODUCT_SELECT + "WHERE p.category_id=%s AND p.id<>%s ORDER BY p.featured DESC,p.id LIMIT 4",
                       (product["category_id"], product_id))
    variant = model_variant(product["sku"])
    return render_template("product.html", page="product", product=product, specs=specs,
                           reviews=reviews, related=related, variant=variant)


def model_variant(sku):
    legacy = {"L-101": 0, "L-102": 1, "O-201": 2, "O-202": 3,
              "A-301": 4, "A-302": 5, "A-303": 6, "L-103": 7}
    return int(sku[-2:]) - 1 if sku.startswith(("DD-", "DF-")) and sku[-2:].isdigit() else legacy.get(sku, 0)


@app.get("/workspace")
def workspace():
    products = all_rows("SELECT p.id,p.sku,p.name,p.price,c.name category,ph.file_path "
                        "FROM products p JOIN categories c ON c.id=p.category_id "
                        "LEFT JOIN product_photos ph ON ph.product_id=p.id ORDER BY c.name,p.name")
    catalog = [{"id": p["id"], "sku": p["sku"], "name": p["name"], "category": p["category"],
                "price": float(p["price"]), "variant": model_variant(p["sku"]),
                "image": url_for("static", filename=p["file_path"] or "art/placeholder.svg")}
               for p in products]
    return render_template("workspace.html", page="workspace", catalog=catalog)


@app.get("/cart-preview")
def cart_preview():
    items = cart_items()
    return jsonify(items=[{"id": i["id"], "name": i["name"], "quantity": i["quantity"],
                           "price": str(i["price"]), "image_url": url_for("static", filename=i["photo_path"] or
                               ("art/" + (i["image_key"] or "placeholder") + ".svg"))} for i in items],
                   subtotal=str(subtotal(items)))


@app.get("/photo-credits")
def photo_credits():
    credits = all_rows("SELECT p.name,ph.* FROM product_photos ph JOIN products p ON p.id=ph.product_id "
                       "WHERE ph.reference_path IS NOT NULL ORDER BY p.name")
    return render_template("photo_credits.html", page="credits", credits=credits)


@app.context_processor
def studio_context():
    def catalog_link(**changes):
        args = request.args.to_dict()
        args.update(changes)
        return url_for("show", page="favorites" if request.view_args.get("page") == "favorites" else "catalog", **args)
    return {"cart_count": cart_count(), "saved_ids": favorite_ids(), "delivery_options": DELIVERY,
            "catalog_link": catalog_link}


@app.after_request
def live_action(response):
    if request.endpoint == "action" and request.headers.get("X-DeskDock-Async") == "1" and response.status_code == 302:
        messages = get_flashed_messages(with_categories=True)
        return jsonify(redirect=response.location, messages=messages, cart_count=cart_count(),
                       saved_ids=favorite_ids())
    return response


@app.route("/", defaults={"page": "catalog"})
@app.route("/<page>")
def show(page):
    public = {"catalog", "login", "register", "cart"}
    customer = {"checkout", "orders", "favorites"}
    admin = {"admin", "inventory", "suppliers", "promos", "reports", "manage-orders", "activity", "collections"}
    if page not in public | customer | admin | {"profile"}:
        abort(404)
    if page not in public:
        required = "admin" if page in admin else "customer" if page in customer else None
        if not g.user or (required and g.user["role"] != required):
            if page == "checkout" and not g.user:
                session["after_login"] = "checkout"
            flash("Please sign in with the appropriate account.")
            return redirect(page_url("login"))
    if page == "login" and request.args.get("next") == "checkout":
        session["after_login"] = "checkout"
    data = {"page": page}
    if page == "catalog":
        data.update(catalog_data())
    elif page == "favorites":
        data.update(catalog_data(saved_only=True))
    elif page in {"cart", "checkout"}:
        items = cart_items()
        data.update(items=items, quote=cart_quote(items), promo_code=session.get("promo", ""))
        if page == "cart":
            selected = [i["id"] for i in items] or [0]
            placeholders = ",".join(["%s"] * len(selected))
            data["suggestions"] = all_rows(PRODUCT_SELECT + "WHERE p.featured=1 AND p.stock>0 "
                "AND p.id NOT IN (" + placeholders + ") ORDER BY p.id DESC LIMIT 4", selected)
    elif page in {"orders", "manage-orders"}:
        sql = ("SELECT o.*,u.name customer,p.code,COALESCE(t.gross,0) gross FROM customer_orders o "
               "JOIN users u ON u.id=o.user_id LEFT JOIN promos p ON p.id=o.promo_id "
               "LEFT JOIN (SELECT order_id,SUM(quantity*unit_price) gross FROM order_items GROUP BY order_id) t "
               "ON t.order_id=o.id")
        values = ()
        if page == "orders":
            sql += " WHERE o.user_id=%s"
            values = (g.user["id"],)
        orders = all_rows(sql + " ORDER BY o.id DESC", values)
        for order in orders:
            order["items"] = all_rows(
                "SELECT p.name,i.quantity,i.unit_price FROM order_items i "
                "JOIN products p ON p.id=i.product_id WHERE i.order_id=%s", (order["id"],))
            order["events"] = all_rows("SELECT status,created_at FROM order_events WHERE order_id=%s ORDER BY id", (order["id"],))
        data["orders"] = orders
    elif page == "admin":
        data["stats"] = [
            ("Products", first("SELECT COUNT(*) n FROM products")["n"]),
            ("Low stock", first("SELECT COUNT(*) n FROM products WHERE stock<=reorder_level")["n"]),
            ("Pending deliveries", first("SELECT COUNT(*) n FROM supplier_orders WHERE status='pending'")["n"]),
            ("Placed orders", first("SELECT COUNT(*) n FROM customer_orders WHERE status='placed'")["n"]),
        ]
    elif page == "inventory":
        edit_id = request.args.get("edit", type=int)
        data.update(edit=first("SELECT * FROM products WHERE id=%s", (edit_id,)) if edit_id else None,
                    categories=all_rows("SELECT * FROM categories ORDER BY name"),
                    brands=all_rows("SELECT * FROM brands ORDER BY name"),
                    suppliers=all_rows("SELECT * FROM suppliers ORDER BY name"),
                    products=all_rows("SELECT p.*,s.name supplier FROM products p "
                                      "JOIN suppliers s ON s.id=p.supplier_id ORDER BY p.name"))
    elif page == "suppliers":
        orders = all_rows("SELECT o.*,s.name supplier FROM supplier_orders o "
                          "JOIN suppliers s ON s.id=o.supplier_id ORDER BY o.id DESC")
        for order in orders:
            order["items"] = all_rows(
                "SELECT p.name,i.quantity,i.unit_cost FROM supplier_order_items i "
                "JOIN products p ON p.id=i.product_id WHERE i.supplier_order_id=%s", (order["id"],))
        data.update(orders=orders, products=all_rows(
            "SELECT p.id,p.name,s.name supplier FROM products p JOIN suppliers s ON s.id=p.supplier_id ORDER BY p.name"))
    elif page == "promos":
        data["promos"] = all_rows("SELECT * FROM promos ORDER BY id DESC")
    elif page == "activity":
        data["movements"] = all_rows("SELECT m.*,p.name FROM stock_movements m "
                                     "JOIN products p ON p.id=m.product_id ORDER BY m.id DESC LIMIT 150")
    elif page == "collections":
        data.update(categories=all_rows("SELECT * FROM categories ORDER BY name"),
                    brands=all_rows("SELECT * FROM brands ORDER BY name"), icons=CATEGORY_ICONS)
    elif page == "reports":
        gross = "(SELECT order_id,SUM(quantity*unit_price) gross FROM order_items GROUP BY order_id)"
        data["sales"] = first(f"SELECT COUNT(*) n,COALESCE(SUM(t.gross-o.discount_amount),0) net "
                              f"FROM customer_orders o JOIN {gross} t ON t.order_id=o.id")
        data["top"] = all_rows(f"SELECT u.name,COUNT(o.id) orders_count,SUM(t.gross-o.discount_amount) spend "
                               f"FROM customer_orders o JOIN users u ON u.id=o.user_id JOIN {gross} t ON t.order_id=o.id "
                               "GROUP BY u.id,u.name ORDER BY spend DESC LIMIT 10")
        data["best"] = all_rows("SELECT p.name,SUM(i.quantity) units FROM order_items i "
                                "JOIN products p ON p.id=i.product_id GROUP BY p.id,p.name ORDER BY units DESC LIMIT 10")
        data["usage"] = all_rows("SELECT p.code,COUNT(o.id) uses_count,COALESCE(SUM(o.discount_amount),0) discount "
                                 "FROM promos p LEFT JOIN customer_orders o ON o.promo_id=p.id GROUP BY p.id,p.code")
        data["pending"] = all_rows("SELECT o.id,s.name FROM supplier_orders o JOIN suppliers s ON s.id=o.supplier_id "
                                   "WHERE o.status='pending' ORDER BY o.id")
    return render_template("pages.html", **data)


@app.post("/action/<action>")
def action(action):
    form = request.form
    back = form.get("back", "catalog")
    allowed = {"catalog", "login", "register", "profile", "cart", "checkout", "orders", "favorites",
               "admin", "inventory", "suppliers", "promos", "reports", "manage-orders", "activity", "collections", "product"}
    if back not in allowed:
        back = "catalog"
    def return_back():
        if back == "product":
            return redirect(url_for("product_detail", product_id=positive(form.get("id"))))
        return redirect(page_url(back))
    try:
        if action == "register":
            name = form.get("name", "").strip()
            email = form.get("email", "").strip().lower()
            password = form.get("password", "")
            if not name or len(name) > 100 or "@" not in email or len(email) > 190 or len(password) < 8:
                raise ValueError("Enter a name, email and password of at least 8 characters.")
            execute("INSERT INTO users(name,email,password_hash) VALUES(%s,%s,%s)",
                    (name, email, generate_password_hash(password)))
            flash("Account created. Please sign in.")
            return redirect(page_url("login"))
        if action == "login":
            account = first("SELECT * FROM users WHERE email=%s", (form.get("email", "").strip().lower(),))
            if not account or not check_password_hash(account["password_hash"], form.get("password", "")):
                raise ValueError("Email or password is incorrect.")
            guest_cart = session.get("guest_cart", {})
            promo = session.get("promo")
            destination = session.get("after_login", "catalog")
            if account["role"] == "customer" and guest_cart:
                merge_guest_cart(account["id"], guest_cart)
            session.clear()
            session["user_id"] = account["id"]
            if promo and account["role"] == "customer":
                session["promo"] = promo
            flash(f"Welcome, {account['name']}.")
            return redirect(page_url("admin" if account["role"] == "admin" else
                                     "checkout" if destination == "checkout" else "catalog"))
        if action == "logout":
            session.clear()
            flash("Signed out.")
            return redirect(page_url("catalog"))
        if not g.user and action in {"add-cart", "update-cart"}:
            product = positive(form.get("id"))
            cart = dict(session.get("guest_cart", {}))
            key = str(product)
            if action == "update-cart" and "remove" in form:
                cart.pop(key, None)
            else:
                qty = positive(form.get("quantity"))
                if action == "add-cart":
                    qty += cart.get(key, 0)
                item = first("SELECT stock FROM products WHERE id=%s", (product,))
                if not item or qty > item["stock"]:
                    raise ValueError("Not enough stock for that quantity.")
                cart[key] = qty
            session["guest_cart"] = cart
            flash("Added to your cart." if action == "add-cart" else "Cart updated.")
            return redirect(page_url("cart"))
        if action in {"apply-promo", "clear-promo"} and (not g.user or g.user["role"] == "customer"):
            if action == "apply-promo":
                code = form.get("promo", "").strip().upper()
                if not active_promo(code):
                    raise ValueError("That promo code is unavailable.")
                session["promo"] = code
                flash("Promo applied.")
            else:
                session.pop("promo", None)
                flash("Promo removed.")
            return return_back()
        if not g.user:
            raise ValueError("Please sign in first.")
        uid = g.user["id"]
        if action == "profile":
            name, address = form.get("name", "").strip(), form.get("address", "").strip()
            if not name or len(name) > 100 or len(address) > 300:
                raise ValueError("Check your name and address.")
            execute("UPDATE users SET name=%s,address=%s WHERE id=%s", (name, address, uid))
            flash("Profile updated.")
            return redirect(page_url("profile"))
        customer_actions = {"add-cart", "update-cart", "checkout", "favorite", "review", "apply-promo", "clear-promo"}
        admin_actions = {"product", "photos", "reorder", "receive", "promo", "toggle-promo", "ship", "category", "brand"}
        if action in customer_actions and g.user["role"] != "customer":
            raise ValueError("Customer account required.")
        if action in admin_actions and g.user["role"] != "admin":
            raise ValueError("Admin account required.")
        if action == "photos":
            product_id = form.get("id", type=int)
            files = request.files.getlist("photos")
            if not files or not any(f.filename for f in files):
                raise ValueError("Choose at least one image.")
            if product_id and len(files) != 1:
                raise ValueError("Choose one photo for the selected product.")
            upload_dir = Path(app.static_folder) / "uploads"
            upload_dir.mkdir(parents=True, exist_ok=True)
            saved, skipped = 0, []
            for photo in files[:100]:
                if not photo.filename:
                    continue
                filename = Path(photo.filename.replace(chr(92), "/")).stem
                product = first("SELECT id FROM products WHERE " + ("id=%s" if product_id else "sku=%s"),
                                (product_id if product_id else filename,))
                if not product:
                    skipped.append(photo.filename)
                    continue
                try:
                    with Image.open(photo.stream) as image:
                        image = ImageOps.exif_transpose(image).convert("RGB")
                        image.thumbnail((1400, 1400))
                        path = f"uploads/product-{product['id']}.webp"
                        image.save(upload_dir / f"product-{product['id']}.webp", "WEBP", quality=88)
                except (UnidentifiedImageError, OSError, ValueError, Image.DecompressionBombError):
                    skipped.append(photo.filename)
                    continue
                execute("INSERT INTO product_photos(product_id,file_path) VALUES(%s,%s) "
                        "ON DUPLICATE KEY UPDATE file_path=VALUES(file_path)", (product["id"], path))
                saved += 1
            message = f"Saved {saved} product photo(s)."
            if skipped or len(files) > 100:
                message += f" Skipped {len(skipped) + max(0, len(files)-100)} unmatched or unreadable file(s)."
            flash(message)
            return redirect(url_for("show", page="inventory", **({"edit": product_id} if product_id else {})))
        if action == "favorite":
            product = positive(form.get("id"))
            with transaction():
                existing = first("SELECT product_id FROM favorites WHERE user_id=%s AND product_id=%s FOR UPDATE", (uid, product))
                if existing:
                    execute("DELETE FROM favorites WHERE user_id=%s AND product_id=%s", (uid, product))
                else:
                    execute("INSERT INTO favorites(user_id,product_id) VALUES(%s,%s)", (uid, product))
            flash("Removed from saved items." if existing else "Saved to your collection.")
            return return_back()
        if action == "review":
            product, rating = positive(form.get("id")), positive(form.get("rating"))
            comment = form.get("comment", "").strip()
            if rating > 5 or not comment or len(comment) > 600:
                raise ValueError("Choose a rating and add a short review.")
            execute("INSERT INTO product_reviews(user_id,product_id,rating,review_text) VALUES(%s,%s,%s,%s) "
                    "ON DUPLICATE KEY UPDATE rating=VALUES(rating),review_text=VALUES(review_text)",
                    (uid, product, rating, comment))
            flash("Your review has been saved.")
            return return_back()
        if action == "add-cart":
            product, qty = positive(form.get("id")), positive(form.get("quantity"))
            with transaction():
                item = first("SELECT stock FROM products WHERE id=%s FOR UPDATE", (product,))
                existing = first("SELECT quantity FROM cart_items WHERE user_id=%s AND product_id=%s FOR UPDATE",
                                 (uid, product))
                if not item or qty + (existing["quantity"] if existing else 0) > item["stock"]:
                    raise ValueError("Not enough stock for that quantity.")
                execute("INSERT INTO cart_items(user_id,product_id,quantity) VALUES(%s,%s,%s) "
                        "ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity)", (uid, product, qty))
            flash("Added to your cart.")
            return redirect(page_url("cart"))
        if action == "update-cart":
            product = positive(form.get("id"))
            if "remove" in form:
                execute("DELETE FROM cart_items WHERE user_id=%s AND product_id=%s", (uid, product))
            else:
                qty = positive(form.get("quantity"))
                item = first("SELECT stock FROM products WHERE id=%s", (product,))
                if not item or qty > item["stock"]:
                    raise ValueError("Not enough stock for that quantity.")
                execute("UPDATE cart_items SET quantity=%s WHERE user_id=%s AND product_id=%s", (qty, uid, product))
            flash("Cart updated.")
            return redirect(page_url("cart"))
        if action == "checkout":
            address = form.get("address", "").strip()
            method = form.get("payment")
            delivery = form.get("delivery", "standard")
            city, postal = form.get("city", "").strip(), form.get("postal", "").strip()
            phone = form.get("phone", "").strip()
            if (not address or len(address) > 300 or not city or len(city) > 100 or len(postal) > 20
                    or not phone or len(phone) > 30 or delivery not in DELIVERY
                    or method not in {"demo_card", "cash_on_delivery"}):
                raise ValueError("Complete your delivery details and payment choice.")
            with transaction():
                items = cart_items(lock=True)
                if not items:
                    raise ValueError("Your cart is empty.")
                if any(i["quantity"] > i["stock"] for i in items):
                    raise ValueError("Stock changed. Please update your cart.")
                quote = cart_quote(items, delivery, lock=True)
                promo = quote["promo"]
                if session.get("promo") and not promo:
                    raise ValueError("This promo code is unavailable.")
                order_id = execute(
                    "INSERT INTO customer_orders(user_id,promo_id,discount_amount,shipping_address,payment_method,"
                    "shipping_fee,delivery_method,shipping_city,postal_code,contact_phone) "
                    "VALUES(%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)",
                    (uid, promo["id"] if promo else None, quote["discount"], address, method,
                     quote["shipping"], delivery, city, postal, phone))
                for item in items:
                    execute("INSERT INTO order_items(order_id,product_id,quantity,unit_price) VALUES(%s,%s,%s,%s)",
                            (order_id, item["id"], item["quantity"], item["price"]))
                execute("DELETE FROM cart_items WHERE user_id=%s", (uid,))
            session.pop("promo", None)
            flash(f"Order #{order_id} placed.")
            return redirect(page_url("orders"))
        if action == "product":
            product = int(form.get("id", 0))
            name, sku = form.get("name", "").strip(), form.get("sku", "").strip()
            description = form.get("description", "").strip()
            category, level = positive(form.get("category")), int(form.get("level", 5))
            price = amount(form.get("price"))
            if not name or len(name) > 120 or not sku or len(sku) > 30 or level < 0:
                raise ValueError("Check the product details.")
            brand = int(form.get("brand", 0)) or None
            featured = int("featured" in form)
            if product:
                execute("UPDATE products SET sku=%s,name=%s,description=%s,category_id=%s,price=%s,reorder_level=%s,"
                        "brand_id=%s,featured=%s WHERE id=%s", (sku, name, description, category, price, level, brand, featured, product))
            else:
                stock = int(form.get("stock", 0))
                if stock < 0:
                    raise ValueError("Opening stock cannot be negative.")
                execute("INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured) "
                        "VALUES(%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)",
                        (sku, name, description, category, positive(form.get("supplier")), price, stock, level, brand, featured))
            flash("Product saved.")
            return redirect(page_url("inventory"))
        if action == "category":
            name, intro, icon = form.get("name", "").strip(), form.get("intro", "").strip(), form.get("icon")
            if not name or len(name) > 80 or len(intro) > 200 or icon not in CATEGORY_ICONS:
                raise ValueError("Check the category details.")
            execute("INSERT INTO categories(name,icon,intro) VALUES(%s,%s,%s)", (name, icon, intro))
            flash("Category created.")
            return redirect(page_url("collections"))
        if action == "brand":
            name = form.get("name", "").strip()
            if not name or len(name) > 80:
                raise ValueError("Enter a brand name.")
            execute("INSERT INTO brands(name) VALUES(%s)", (name,))
            flash("Brand created.")
            return redirect(page_url("collections"))
        if action == "reorder":
            product, qty, cost = positive(form.get("id")), positive(form.get("quantity")), amount(form.get("cost"))
            with transaction():
                item = first("SELECT supplier_id FROM products WHERE id=%s FOR UPDATE", (product,))
                if not item:
                    raise ValueError("Product not found.")
                order_id = execute("INSERT INTO supplier_orders(supplier_id) VALUES(%s)", (item["supplier_id"],))
                execute("INSERT INTO supplier_order_items VALUES(%s,%s,%s,%s)", (order_id, product, qty, cost))
            flash("Supplier order created.")
            return redirect(page_url("suppliers"))
        if action == "receive":
            with transaction():
                order = first("SELECT status FROM supplier_orders WHERE id=%s FOR UPDATE", (positive(form.get("id")),))
                if not order or order["status"] != "pending":
                    raise ValueError("This order cannot be received.")
                execute("UPDATE supplier_orders SET status='received' WHERE id=%s", (positive(form.get("id")),))
            flash("Delivery received and stock updated.")
            return redirect(page_url("suppliers"))
        if action == "promo":
            code = form.get("code", "").strip().upper()
            percent = amount(form.get("percent"))
            start, end = form.get("start", ""), form.get("end", "")
            if not code or len(code) > 30 or percent > 100 or not start or end < start:
                raise ValueError("Check the promo details.")
            execute("INSERT INTO promos(code,percent_off,starts_on,ends_on) VALUES(%s,%s,%s,%s)",
                    (code, percent, start, end))
            flash("Promo created.")
            return redirect(page_url("promos"))
        if action == "toggle-promo":
            execute("UPDATE promos SET active=NOT active WHERE id=%s", (positive(form.get("id")),))
            flash("Promo updated.")
            return redirect(page_url("promos"))
        if action == "ship":
            order_id = positive(form.get("id"))
            with transaction():
                order = first("SELECT status FROM customer_orders WHERE id=%s FOR UPDATE", (order_id,))
                if not order or order["status"] == "delivered":
                    raise ValueError("Order cannot be updated.")
                status = "shipped" if order["status"] == "placed" else "delivered"
                execute("UPDATE customer_orders SET status=%s WHERE id=%s", (status, order_id))
            flash("Order status updated.")
            return redirect(page_url("manage-orders"))
        raise ValueError("Unknown action.")
    except (ValueError, pymysql.MySQLError) as error:
        flash(str(error) if isinstance(error, ValueError) else "The database could not save that change. Check the details.", "error")
        return return_back()


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=int(os.getenv("DESKDOCK_APP_PORT", "8000")))
