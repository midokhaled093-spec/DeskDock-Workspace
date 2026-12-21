# DeskDock Workspace

An interactive Python, Flask and MySQL marketplace for futuristic studios and offices. The sample catalog contains **136 products across 17 categories**, including modern furniture, desks, technology and design books.

## What is new

- **Design a space** opens an empty 3D room. Drag products from the library or use + to add them.
- Move items by dragging, rotate or duplicate the selection, change room size, and switch between top and 3D views.
- Desks carry items placed on their surfaces when moved. Save a layout in your browser or export and import a layout file.
- Use **Admin → Inventory → Product photos** to replace product images individually or in batches.

- Violet and cyan design with a responsive storefront.
- A live 3D workspace you can drag to rotate, zoom and relight.
- Original studio renders for every sample product. Open a product and select **View in 3D** to rotate its model or **Expand image** to enlarge the render.
- Selected products include separately credited reference photographs. The catalog names and products are fictional, and the photos are illustrative.
- Existing cart, favorites, checkout, order history, inventory and reporting workflows remain available.
- MySQL stores each product's render path and optional photo attribution in `product_photos`.

## Before upgrading

If you already have DeskDock Future working, keep its database. This version uses the same schema and needs no new SQL migration. Install the updated Python requirements before starting it.

Keep your old project folder and back up your `deskdock_python` database. Stop the old app with **Ctrl + C**. The SQL upgrades are intended to run once each. Importing the baseline again into an existing database can cause duplicate data.

From the extracted **DeskDock-Future** folder in VS Code, open **Terminal → New Terminal**.

### If you already use DeskDock Studio

Run only this migration once.

```powershell
mysql -u root -p -e "source database_future.sql"
```

### If you use the earlier DeskDock Python project

Run these in order once.

```powershell
mysql -u root -p -e "source database_upgrade.sql"
mysql -u root -p -e "source database_future.sql"
```

### If you are starting with a new, empty database

```powershell
mysql -u root -p -e "source database_DDL.sql"
mysql -u root -p -e "source database_DML.sql"
mysql -u root -p -e "source database_upgrade.sql"
mysql -u root -p -e "source database_future.sql"
```

Enter your MySQL password when prompted. Omit `-p` if your local account has no password. If `mysql` is not recognized, replace it with `& "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe"`.

If a migration stops partway through, keep your backup and review the error before retrying. The migrations add data and are not designed to be repeated.

## Run in VS Code

Use Python 3.10 or newer and MySQL 8.0.16 or newer.

```powershell
py -3 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
```

If your MySQL account has a password, enter it in the same terminal.

```powershell
$env:DESKDOCK_PASSWORD = Read-Host "MySQL password"
```

Start the app.

```powershell
.\.venv\Scripts\python.exe app.py
```

Open http://127.0.0.1:8000. Press **Ctrl + C** to stop. The default MySQL connection uses `127.0.0.1:3306` and user `root`. Set `DESKDOCK_HOST`, `DESKDOCK_PORT` or `DESKDOCK_USER` in the terminal if your setup differs.

## Demo accounts

| Role | Email | Password |
| --- | --- | --- |
| Admin | admin@deskdock.test | password |
| Customer | mariam@deskdock.test | password |
| Customer | omar@deskdock.test | password |
| Customer | nour@deskdock.test | password |

These are included in the baseline sample data. Existing accounts remain unchanged when upgrading.

## Explore

Open **Design a space** from the navigation. Drag an item onto the room, or select + in the library. Drag empty space to orbit, scroll to zoom, and select an item to rotate, duplicate or remove it. Keyboard arrows move the selection when the room is focused. Press R to rotate.

## Add your own product photos

Sign in as the admin and open **Inventory**. Select **Edit** for a product, choose an image under **Product photos**, then select **Save photo**.

For a batch, name each local file after the product SKU, for example `DD-LIT-01.jpg` or `DF-FUR-01.png`. Select the files together under **Batch photos** and choose **Import photos**. Use batches of up to 100 files and 100 MB total. Unmatched or unreadable files are reported.

Photos stay on the computer running the website in `website/static/uploads/`. Back up this folder along with your database. Use images you own or have permission to use. There is no need to upload photos to the chat.

1. Drag the workspace on the home page and select a lighting color.
2. Browse the furniture, desk and book categories or search the catalog.
3. Open any sample product and choose **View in 3D**.
4. Add items to the cart, apply `WELCOME10` and complete the guided checkout.
5. Sign in as an admin to manage inventory, orders, categories and promotions.

The 3D viewer needs a browser with WebGL enabled. A static preview is shown on the home page when 3D is unavailable. The catalog renders remain available.

## Project files

- `app.py` contains the Flask application and database workflows.
- `website/templates/` contains the page templates.
- `website/static/` contains styles, interactions, 3D models, renders and reference photos.
- `database_DDL.sql` and `database_DML.sql` create and populate the baseline.
- `database_upgrade.sql` adds the Studio schema and catalog.
- `database_future.sql` adds the Future categories, products and image records.
- `report.pdf` is the course report. `report-source.html` and `report-assets/` contain its editable source and screenshots.
- The website's **Photo credits** page lists source and license links for reference photographs. Three.js license information is in `website/static/vendor/THREE-LICENSE.txt`.

## Scope

This is a local course demonstration. Products, reviews, prices and delivery fees are sample data. Payments are simulated and no real card details are collected. A commercial launch would require real product photography and inventory data, payment and fulfillment integrations, tax handling, hosting, monitoring and operational processes.

Add the four group members' actual names and contributions to the report before submission.
