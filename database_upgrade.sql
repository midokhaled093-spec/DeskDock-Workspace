USE deskdock_python;
-- Run once after the original DeskDock Python database has been imported.
CREATE TABLE brands (
  id SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(80) NOT NULL UNIQUE
) ENGINE=InnoDB;
ALTER TABLE categories
  ADD COLUMN icon VARCHAR(32) NOT NULL DEFAULT 'box',
  ADD COLUMN intro VARCHAR(200) NOT NULL DEFAULT '';
ALTER TABLE products
  ADD COLUMN brand_id SMALLINT UNSIGNED NULL,
  ADD COLUMN featured BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN image_key VARCHAR(40) NOT NULL DEFAULT '',
  ADD FOREIGN KEY (brand_id) REFERENCES brands(id),
  ADD INDEX catalog_category_price (category_id,price);
CREATE TABLE product_specs (
  product_id INT UNSIGNED NOT NULL,
  spec_name VARCHAR(60) NOT NULL,
  spec_value VARCHAR(150) NOT NULL,
  PRIMARY KEY (product_id,spec_name),
  FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE favorites (
  user_id INT UNSIGNED NOT NULL,
  product_id INT UNSIGNED NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id,product_id),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE product_reviews (
  user_id INT UNSIGNED NOT NULL,
  product_id INT UNSIGNED NOT NULL,
  rating TINYINT UNSIGNED NOT NULL CHECK (rating BETWEEN 1 AND 5),
  review_text VARCHAR(600) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id,product_id),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE
) ENGINE=InnoDB;
ALTER TABLE customer_orders
  ADD COLUMN shipping_fee DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (shipping_fee >= 0),
  ADD COLUMN delivery_method ENUM('legacy','standard','express','pickup') NOT NULL DEFAULT 'legacy',
  ADD COLUMN shipping_city VARCHAR(100) NOT NULL DEFAULT '',
  ADD COLUMN postal_code VARCHAR(20) NOT NULL DEFAULT '',
  ADD COLUMN contact_phone VARCHAR(30) NOT NULL DEFAULT '';
CREATE TABLE order_events (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  order_id INT UNSIGNED NOT NULL,
  status ENUM('placed','shipped','delivered') NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (order_id) REFERENCES customer_orders(id),
  INDEX (order_id,created_at)
) ENGINE=InnoDB;
INSERT INTO order_events(order_id,status,created_at)
  SELECT id,status,created_at FROM customer_orders;
CREATE TABLE stock_movements (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  product_id INT UNSIGNED NOT NULL,
  delta INT NOT NULL,
  balance INT NOT NULL CHECK (balance >= 0),
  event_type VARCHAR(30) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (product_id) REFERENCES products(id),
  INDEX (product_id,created_at)
) ENGINE=InnoDB;
INSERT INTO stock_movements(product_id,delta,balance,event_type)
  SELECT id,stock,stock,'opening' FROM products;
DELIMITER //
CREATE TRIGGER studio_stock_opening AFTER INSERT ON products FOR EACH ROW
BEGIN
  INSERT INTO stock_movements(product_id,delta,balance,event_type)
    VALUES(NEW.id,NEW.stock,NEW.stock,'opening');
END//
CREATE TRIGGER studio_stock_history AFTER UPDATE ON products FOR EACH ROW
BEGIN
  IF NEW.stock <> OLD.stock THEN
    INSERT INTO stock_movements(product_id,delta,balance,event_type)
      VALUES(NEW.id,NEW.stock-OLD.stock,NEW.stock,'stock_change');
  END IF;
END//
CREATE TRIGGER studio_order_created AFTER INSERT ON customer_orders FOR EACH ROW
BEGIN
  INSERT INTO order_events(order_id,status) VALUES(NEW.id,NEW.status);
END//
CREATE TRIGGER studio_order_status AFTER UPDATE ON customer_orders FOR EACH ROW
BEGIN
  IF NEW.status <> OLD.status THEN
    INSERT INTO order_events(order_id,status) VALUES(NEW.id,NEW.status);
  END IF;
END//
DELIMITER ;

INSERT INTO brands(name) VALUES ('Aster Works'),('Form & Field'),('Orbit Office'),('Northline'),('Modo Studio'),('Sora Supply');
INSERT INTO categories(name,icon,intro) VALUES('Lighting','lamp','Layered light for focused work.') ON DUPLICATE KEY UPDATE icon=VALUES(icon),intro=VALUES(intro);
INSERT INTO categories(name,icon,intro) VALUES('Organization','shelf','Make room for better ideas.') ON DUPLICATE KEY UPDATE icon=VALUES(icon),intro=VALUES(intro);
INSERT INTO categories(name,icon,intro) VALUES('Keyboards','keyboard','Comfortable layouts for every workflow.') ON DUPLICATE KEY UPDATE icon=VALUES(icon),intro=VALUES(intro);
INSERT INTO categories(name,icon,intro) VALUES('Mice','mouse','Precise control, all day.') ON DUPLICATE KEY UPDATE icon=VALUES(icon),intro=VALUES(intro);
INSERT INTO categories(name,icon,intro) VALUES('Audio','audio','Sound for calls and deep focus.') ON DUPLICATE KEY UPDATE icon=VALUES(icon),intro=VALUES(intro);
INSERT INTO categories(name,icon,intro) VALUES('Displays','display','A clearer view of your workspace.') ON DUPLICATE KEY UPDATE icon=VALUES(icon),intro=VALUES(intro);
INSERT INTO categories(name,icon,intro) VALUES('Chairs','chair','Support for long working sessions.') ON DUPLICATE KEY UPDATE icon=VALUES(icon),intro=VALUES(intro);
INSERT INTO categories(name,icon,intro) VALUES('Connectivity','hub','Connect your devices with ease.') ON DUPLICATE KEY UPDATE icon=VALUES(icon),intro=VALUES(intro);
INSERT INTO categories(name,icon,intro) VALUES('Power','power','Reliable power across your desk.') ON DUPLICATE KEY UPDATE icon=VALUES(icon),intro=VALUES(intro);
INSERT INTO categories(name,icon,intro) VALUES('Storage','storage','Keep files and equipment close.') ON DUPLICATE KEY UPDATE icon=VALUES(icon),intro=VALUES(intro);
INSERT INTO categories(name,icon,intro) VALUES('Stationery','paper','Thoughtful tools for notes and plans.') ON DUPLICATE KEY UPDATE icon=VALUES(icon),intro=VALUES(intro);
INSERT INTO categories(name,icon,intro) VALUES('Laptop Stands','stand','Raise your screen to a better angle.') ON DUPLICATE KEY UPDATE icon=VALUES(icon),intro=VALUES(intro);
UPDATE categories SET icon='box',intro='Everyday finishing touches for your desk.' WHERE name='Accessories';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-LIT-01','Halo Task Lamp','Halo Task Lamp brings considered design to your workspace. Layered light for focused work.',c.id,1,790,4,5,b.id,1,'DD-LIT-01' FROM categories c JOIN brands b WHERE c.name='Lighting' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Light source','LED' FROM products WHERE sku='DD-LIT-01';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 1' FROM products WHERE sku='DD-LIT-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-LIT-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-LIT-01';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-LIT-02','Arc Studio Lamp','Arc Studio Lamp brings considered design to your workspace. Layered light for focused work.',c.id,1,855,7,5,b.id,0,'DD-LIT-02' FROM categories c JOIN brands b WHERE c.name='Lighting' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Light source','LED' FROM products WHERE sku='DD-LIT-02';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 2' FROM products WHERE sku='DD-LIT-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-LIT-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-LIT-02';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-LIT-03','Beam Monitor Light','Beam Monitor Light brings considered design to your workspace. Layered light for focused work.',c.id,1,920,10,5,b.id,0,'DD-LIT-03' FROM categories c JOIN brands b WHERE c.name='Lighting' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Light source','LED' FROM products WHERE sku='DD-LIT-03';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 3' FROM products WHERE sku='DD-LIT-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-LIT-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-LIT-03';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-LIT-04','Contour Floor Light','Contour Floor Light brings considered design to your workspace. Layered light for focused work.',c.id,1,985,13,5,b.id,0,'DD-LIT-04' FROM categories c JOIN brands b WHERE c.name='Lighting' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Light source','LED' FROM products WHERE sku='DD-LIT-04';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 4' FROM products WHERE sku='DD-LIT-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-LIT-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-LIT-04';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-LIT-05','Halo Mini Lamp','Halo Mini Lamp brings considered design to your workspace. Layered light for focused work.',c.id,1,1050,16,5,b.id,0,'DD-LIT-05' FROM categories c JOIN brands b WHERE c.name='Lighting' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Light source','LED' FROM products WHERE sku='DD-LIT-05';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 5' FROM products WHERE sku='DD-LIT-05';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-LIT-06','Linear Desk Light','Linear Desk Light brings considered design to your workspace. Layered light for focused work.',c.id,1,1115,19,5,b.id,0,'DD-LIT-06' FROM categories c JOIN brands b WHERE c.name='Lighting' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Light source','LED' FROM products WHERE sku='DD-LIT-06';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 6' FROM products WHERE sku='DD-LIT-06';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-LIT-07','Focus Clamp Light','Focus Clamp Light brings considered design to your workspace. Layered light for focused work.',c.id,1,1180,22,5,b.id,0,'DD-LIT-07' FROM categories c JOIN brands b WHERE c.name='Lighting' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Light source','LED' FROM products WHERE sku='DD-LIT-07';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 7' FROM products WHERE sku='DD-LIT-07';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-LIT-08','Dawn Reading Lamp','Dawn Reading Lamp brings considered design to your workspace. Layered light for focused work.',c.id,1,1245,25,5,b.id,0,'DD-LIT-08' FROM categories c JOIN brands b WHERE c.name='Lighting' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Light source','LED' FROM products WHERE sku='DD-LIT-08';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 8' FROM products WHERE sku='DD-LIT-08';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-ORG-01','Elevate Desk Shelf','Elevate Desk Shelf brings considered design to your workspace. Make room for better ideas.',c.id,2,620,11,5,b.id,1,'DD-ORG-01' FROM categories c JOIN brands b WHERE c.name='Organization' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Natural oak' FROM products WHERE sku='DD-ORG-01';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 1' FROM products WHERE sku='DD-ORG-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-ORG-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-ORG-01';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-ORG-02','Frame Monitor Riser','Frame Monitor Riser brings considered design to your workspace. Make room for better ideas.',c.id,2,671,14,5,b.id,0,'DD-ORG-02' FROM categories c JOIN brands b WHERE c.name='Organization' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Natural oak' FROM products WHERE sku='DD-ORG-02';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 2' FROM products WHERE sku='DD-ORG-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-ORG-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-ORG-02';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-ORG-03','Grid Desk Tray','Grid Desk Tray brings considered design to your workspace. Make room for better ideas.',c.id,2,722,17,5,b.id,0,'DD-ORG-03' FROM categories c JOIN brands b WHERE c.name='Organization' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Natural oak' FROM products WHERE sku='DD-ORG-03';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 3' FROM products WHERE sku='DD-ORG-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-ORG-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-ORG-03';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-ORG-04','Fold Document Stand','Fold Document Stand brings considered design to your workspace. Make room for better ideas.',c.id,2,773,20,5,b.id,0,'DD-ORG-04' FROM categories c JOIN brands b WHERE c.name='Organization' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Natural oak' FROM products WHERE sku='DD-ORG-04';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 4' FROM products WHERE sku='DD-ORG-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-ORG-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-ORG-04';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-ORG-05','Stack Desk Organizer','Stack Desk Organizer brings considered design to your workspace. Make room for better ideas.',c.id,2,824,23,5,b.id,0,'DD-ORG-05' FROM categories c JOIN brands b WHERE c.name='Organization' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Natural oak' FROM products WHERE sku='DD-ORG-05';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 5' FROM products WHERE sku='DD-ORG-05';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-ORG-06','Rail Cable Tray','Rail Cable Tray brings considered design to your workspace. Make room for better ideas.',c.id,2,875,26,5,b.id,0,'DD-ORG-06' FROM categories c JOIN brands b WHERE c.name='Organization' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Natural oak' FROM products WHERE sku='DD-ORG-06';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 6' FROM products WHERE sku='DD-ORG-06';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-ORG-07','Studio Pen Caddy','Studio Pen Caddy brings considered design to your workspace. Make room for better ideas.',c.id,2,926,5,5,b.id,0,'DD-ORG-07' FROM categories c JOIN brands b WHERE c.name='Organization' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Natural oak' FROM products WHERE sku='DD-ORG-07';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 7' FROM products WHERE sku='DD-ORG-07';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-ORG-08','Modular Desk Rack','Modular Desk Rack brings considered design to your workspace. Make room for better ideas.',c.id,2,977,8,5,b.id,0,'DD-ORG-08' FROM categories c JOIN brands b WHERE c.name='Organization' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Natural oak' FROM products WHERE sku='DD-ORG-08';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 8' FROM products WHERE sku='DD-ORG-08';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-KEY-01','Atlas 75 Keyboard','Atlas 75 Keyboard brings considered design to your workspace. Comfortable layouts for every workflow.',c.id,3,1350,18,5,b.id,1,'DD-KEY-01' FROM categories c JOIN brands b WHERE c.name='Keyboards' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Layout','English QWERTY' FROM products WHERE sku='DD-KEY-01';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 1' FROM products WHERE sku='DD-KEY-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-KEY-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-KEY-01';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-KEY-02','Pulse TKL Keyboard','Pulse TKL Keyboard brings considered design to your workspace. Comfortable layouts for every workflow.',c.id,3,1462,21,5,b.id,0,'DD-KEY-02' FROM categories c JOIN brands b WHERE c.name='Keyboards' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Layout','English QWERTY' FROM products WHERE sku='DD-KEY-02';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 2' FROM products WHERE sku='DD-KEY-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-KEY-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-KEY-02';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-KEY-03','Studio Compact Keys','Studio Compact Keys brings considered design to your workspace. Comfortable layouts for every workflow.',c.id,3,1574,24,5,b.id,0,'DD-KEY-03' FROM categories c JOIN brands b WHERE c.name='Keyboards' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Layout','English QWERTY' FROM products WHERE sku='DD-KEY-03';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 3' FROM products WHERE sku='DD-KEY-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-KEY-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-KEY-03';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-KEY-04','Vector Full Keyboard','Vector Full Keyboard brings considered design to your workspace. Comfortable layouts for every workflow.',c.id,3,1686,27,5,b.id,1,'DD-KEY-04' FROM categories c JOIN brands b WHERE c.name='Keyboards' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Layout','English QWERTY' FROM products WHERE sku='DD-KEY-04';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 4' FROM products WHERE sku='DD-KEY-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-KEY-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-KEY-04';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-KEY-05','Slate Low Profile','Slate Low Profile brings considered design to your workspace. Comfortable layouts for every workflow.',c.id,3,1798,6,5,b.id,0,'DD-KEY-05' FROM categories c JOIN brands b WHERE c.name='Keyboards' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Layout','English QWERTY' FROM products WHERE sku='DD-KEY-05';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 5' FROM products WHERE sku='DD-KEY-05';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-KEY-06','Orbit Wireless Keys','Orbit Wireless Keys brings considered design to your workspace. Comfortable layouts for every workflow.',c.id,3,1910,9,5,b.id,0,'DD-KEY-06' FROM categories c JOIN brands b WHERE c.name='Keyboards' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Layout','English QWERTY' FROM products WHERE sku='DD-KEY-06';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 6' FROM products WHERE sku='DD-KEY-06';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-KEY-07','Field Mechanical 65','Field Mechanical 65 brings considered design to your workspace. Comfortable layouts for every workflow.',c.id,3,2022,12,5,b.id,0,'DD-KEY-07' FROM categories c JOIN brands b WHERE c.name='Keyboards' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Layout','English QWERTY' FROM products WHERE sku='DD-KEY-07';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 7' FROM products WHERE sku='DD-KEY-07';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-KEY-08','Mono Numeric Pad','Mono Numeric Pad brings considered design to your workspace. Comfortable layouts for every workflow.',c.id,3,2134,15,5,b.id,0,'DD-KEY-08' FROM categories c JOIN brands b WHERE c.name='Keyboards' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Layout','English QWERTY' FROM products WHERE sku='DD-KEY-08';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 8' FROM products WHERE sku='DD-KEY-08';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-MSE-01','Orbit Precision Mouse','Orbit Precision Mouse brings considered design to your workspace. Precise control, all day.',c.id,3,690,25,5,b.id,1,'DD-MSE-01' FROM categories c JOIN brands b WHERE c.name='Mice' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Wireless' FROM products WHERE sku='DD-MSE-01';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 1' FROM products WHERE sku='DD-MSE-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-MSE-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-MSE-01';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-MSE-02','Contour Ergo Mouse','Contour Ergo Mouse brings considered design to your workspace. Precise control, all day.',c.id,3,747,4,5,b.id,0,'DD-MSE-02' FROM categories c JOIN brands b WHERE c.name='Mice' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Wireless' FROM products WHERE sku='DD-MSE-02';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 2' FROM products WHERE sku='DD-MSE-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-MSE-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-MSE-02';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-MSE-03','Vector Travel Mouse','Vector Travel Mouse brings considered design to your workspace. Precise control, all day.',c.id,3,804,7,5,b.id,0,'DD-MSE-03' FROM categories c JOIN brands b WHERE c.name='Mice' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Wireless' FROM products WHERE sku='DD-MSE-03';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 3' FROM products WHERE sku='DD-MSE-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-MSE-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-MSE-03';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-MSE-04','Slate Silent Mouse','Slate Silent Mouse brings considered design to your workspace. Precise control, all day.',c.id,3,861,10,5,b.id,0,'DD-MSE-04' FROM categories c JOIN brands b WHERE c.name='Mice' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Wireless' FROM products WHERE sku='DD-MSE-04';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 4' FROM products WHERE sku='DD-MSE-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-MSE-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-MSE-04';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-MSE-05','Arc Vertical Mouse','Arc Vertical Mouse brings considered design to your workspace. Precise control, all day.',c.id,3,918,13,5,b.id,0,'DD-MSE-05' FROM categories c JOIN brands b WHERE c.name='Mice' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Wireless' FROM products WHERE sku='DD-MSE-05';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 5' FROM products WHERE sku='DD-MSE-05';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-MSE-06','Pulse Studio Mouse','Pulse Studio Mouse brings considered design to your workspace. Precise control, all day.',c.id,3,975,16,5,b.id,0,'DD-MSE-06' FROM categories c JOIN brands b WHERE c.name='Mice' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Wireless' FROM products WHERE sku='DD-MSE-06';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 6' FROM products WHERE sku='DD-MSE-06';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-MSE-07','Field Mini Mouse','Field Mini Mouse brings considered design to your workspace. Precise control, all day.',c.id,3,1032,19,5,b.id,0,'DD-MSE-07' FROM categories c JOIN brands b WHERE c.name='Mice' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Wireless' FROM products WHERE sku='DD-MSE-07';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 7' FROM products WHERE sku='DD-MSE-07';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-MSE-08','Atlas Pro Mouse','Atlas Pro Mouse brings considered design to your workspace. Precise control, all day.',c.id,3,1089,22,5,b.id,0,'DD-MSE-08' FROM categories c JOIN brands b WHERE c.name='Mice' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Wireless' FROM products WHERE sku='DD-MSE-08';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 8' FROM products WHERE sku='DD-MSE-08';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-AUD-01','Studio Monitor Headphones','Studio Monitor Headphones brings considered design to your workspace. Sound for calls and deep focus.',c.id,3,1290,8,5,b.id,1,'DD-AUD-01' FROM categories c JOIN brands b WHERE c.name='Audio' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Bluetooth' FROM products WHERE sku='DD-AUD-01';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 1' FROM products WHERE sku='DD-AUD-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-AUD-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-AUD-01';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-AUD-02','Orbit Desk Speakers','Orbit Desk Speakers brings considered design to your workspace. Sound for calls and deep focus.',c.id,3,1397,11,5,b.id,0,'DD-AUD-02' FROM categories c JOIN brands b WHERE c.name='Audio' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Bluetooth' FROM products WHERE sku='DD-AUD-02';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 2' FROM products WHERE sku='DD-AUD-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-AUD-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-AUD-02';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-AUD-03','Pulse Wireless Headset','Pulse Wireless Headset brings considered design to your workspace. Sound for calls and deep focus.',c.id,3,1504,14,5,b.id,0,'DD-AUD-03' FROM categories c JOIN brands b WHERE c.name='Audio' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Bluetooth' FROM products WHERE sku='DD-AUD-03';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 3' FROM products WHERE sku='DD-AUD-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-AUD-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-AUD-03';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-AUD-04','Field Audio Bar','Field Audio Bar brings considered design to your workspace. Sound for calls and deep focus.',c.id,3,1611,17,5,b.id,1,'DD-AUD-04' FROM categories c JOIN brands b WHERE c.name='Audio' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Bluetooth' FROM products WHERE sku='DD-AUD-04';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 4' FROM products WHERE sku='DD-AUD-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-AUD-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-AUD-04';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-AUD-05','Arc Call Headset','Arc Call Headset brings considered design to your workspace. Sound for calls and deep focus.',c.id,3,1718,20,5,b.id,0,'DD-AUD-05' FROM categories c JOIN brands b WHERE c.name='Audio' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Bluetooth' FROM products WHERE sku='DD-AUD-05';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 5' FROM products WHERE sku='DD-AUD-05';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-AUD-06','Slate Studio Cans','Slate Studio Cans brings considered design to your workspace. Sound for calls and deep focus.',c.id,3,1825,23,5,b.id,0,'DD-AUD-06' FROM categories c JOIN brands b WHERE c.name='Audio' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Bluetooth' FROM products WHERE sku='DD-AUD-06';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 6' FROM products WHERE sku='DD-AUD-06';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-AUD-07','Mono Mini Speakers','Mono Mini Speakers brings considered design to your workspace. Sound for calls and deep focus.',c.id,3,1932,26,5,b.id,0,'DD-AUD-07' FROM categories c JOIN brands b WHERE c.name='Audio' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Bluetooth' FROM products WHERE sku='DD-AUD-07';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 7' FROM products WHERE sku='DD-AUD-07';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-AUD-08','Atlas Focus Headphones','Atlas Focus Headphones brings considered design to your workspace. Sound for calls and deep focus.',c.id,3,2039,5,5,b.id,0,'DD-AUD-08' FROM categories c JOIN brands b WHERE c.name='Audio' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Connection','Bluetooth' FROM products WHERE sku='DD-AUD-08';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 8' FROM products WHERE sku='DD-AUD-08';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-DSP-01','Frame 24 Display','Frame 24 Display brings considered design to your workspace. A clearer view of your workspace.',c.id,3,5490,15,5,b.id,1,'DD-DSP-01' FROM categories c JOIN brands b WHERE c.name='Displays' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Panel','IPS' FROM products WHERE sku='DD-DSP-01';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 1' FROM products WHERE sku='DD-DSP-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-DSP-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-DSP-01';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-DSP-02','Studio 27 Display','Studio 27 Display brings considered design to your workspace. A clearer view of your workspace.',c.id,3,5947,18,5,b.id,0,'DD-DSP-02' FROM categories c JOIN brands b WHERE c.name='Displays' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Panel','IPS' FROM products WHERE sku='DD-DSP-02';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 2' FROM products WHERE sku='DD-DSP-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-DSP-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-DSP-02';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-DSP-03','Vector Wide Display','Vector Wide Display brings considered design to your workspace. A clearer view of your workspace.',c.id,3,6404,21,5,b.id,0,'DD-DSP-03' FROM categories c JOIN brands b WHERE c.name='Displays' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Panel','IPS' FROM products WHERE sku='DD-DSP-03';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 3' FROM products WHERE sku='DD-DSP-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-DSP-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-DSP-03';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-DSP-04','Atlas 32 Display','Atlas 32 Display brings considered design to your workspace. A clearer view of your workspace.',c.id,3,6861,24,5,b.id,0,'DD-DSP-04' FROM categories c JOIN brands b WHERE c.name='Displays' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Panel','IPS' FROM products WHERE sku='DD-DSP-04';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 4' FROM products WHERE sku='DD-DSP-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-DSP-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-DSP-04';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-DSP-05','Slate Pivot Display','Slate Pivot Display brings considered design to your workspace. A clearer view of your workspace.',c.id,3,7318,27,5,b.id,0,'DD-DSP-05' FROM categories c JOIN brands b WHERE c.name='Displays' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Panel','IPS' FROM products WHERE sku='DD-DSP-05';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 5' FROM products WHERE sku='DD-DSP-05';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-DSP-06','Orbit Portable Display','Orbit Portable Display brings considered design to your workspace. A clearer view of your workspace.',c.id,3,7775,6,5,b.id,0,'DD-DSP-06' FROM categories c JOIN brands b WHERE c.name='Displays' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Panel','IPS' FROM products WHERE sku='DD-DSP-06';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 6' FROM products WHERE sku='DD-DSP-06';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-DSP-07','Field Color Display','Field Color Display brings considered design to your workspace. A clearer view of your workspace.',c.id,3,8232,9,5,b.id,0,'DD-DSP-07' FROM categories c JOIN brands b WHERE c.name='Displays' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Panel','IPS' FROM products WHERE sku='DD-DSP-07';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 7' FROM products WHERE sku='DD-DSP-07';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-DSP-08','Arc UltraWide Display','Arc UltraWide Display brings considered design to your workspace. A clearer view of your workspace.',c.id,3,8689,12,5,b.id,0,'DD-DSP-08' FROM categories c JOIN brands b WHERE c.name='Displays' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Panel','IPS' FROM products WHERE sku='DD-DSP-08';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 8' FROM products WHERE sku='DD-DSP-08';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CHR-01','Form Task Chair','Form Task Chair brings considered design to your workspace. Support for long working sessions.',c.id,2,6900,22,5,b.id,1,'DD-CHR-01' FROM categories c JOIN brands b WHERE c.name='Chairs' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Woven mesh' FROM products WHERE sku='DD-CHR-01';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 1' FROM products WHERE sku='DD-CHR-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-CHR-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-CHR-01';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CHR-02','Contour Ergo Chair','Contour Ergo Chair brings considered design to your workspace. Support for long working sessions.',c.id,2,7475,25,5,b.id,0,'DD-CHR-02' FROM categories c JOIN brands b WHERE c.name='Chairs' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Woven mesh' FROM products WHERE sku='DD-CHR-02';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 2' FROM products WHERE sku='DD-CHR-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-CHR-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-CHR-02';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CHR-03','Studio Mesh Chair','Studio Mesh Chair brings considered design to your workspace. Support for long working sessions.',c.id,2,8050,4,5,b.id,0,'DD-CHR-03' FROM categories c JOIN brands b WHERE c.name='Chairs' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Woven mesh' FROM products WHERE sku='DD-CHR-03';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 3' FROM products WHERE sku='DD-CHR-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-CHR-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-CHR-03';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CHR-04','Atlas Work Chair','Atlas Work Chair brings considered design to your workspace. Support for long working sessions.',c.id,2,8625,7,5,b.id,0,'DD-CHR-04' FROM categories c JOIN brands b WHERE c.name='Chairs' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Woven mesh' FROM products WHERE sku='DD-CHR-04';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 4' FROM products WHERE sku='DD-CHR-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-CHR-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-CHR-04';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CHR-05','Field Pivot Chair','Field Pivot Chair brings considered design to your workspace. Support for long working sessions.',c.id,2,9200,10,5,b.id,0,'DD-CHR-05' FROM categories c JOIN brands b WHERE c.name='Chairs' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Woven mesh' FROM products WHERE sku='DD-CHR-05';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 5' FROM products WHERE sku='DD-CHR-05';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CHR-06','Slate Executive Chair','Slate Executive Chair brings considered design to your workspace. Support for long working sessions.',c.id,2,9775,13,5,b.id,0,'DD-CHR-06' FROM categories c JOIN brands b WHERE c.name='Chairs' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Woven mesh' FROM products WHERE sku='DD-CHR-06';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 6' FROM products WHERE sku='DD-CHR-06';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CHR-07','Orbit Draft Chair','Orbit Draft Chair brings considered design to your workspace. Support for long working sessions.',c.id,2,10350,16,5,b.id,0,'DD-CHR-07' FROM categories c JOIN brands b WHERE c.name='Chairs' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Woven mesh' FROM products WHERE sku='DD-CHR-07';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 7' FROM products WHERE sku='DD-CHR-07';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CHR-08','Arc Compact Chair','Arc Compact Chair brings considered design to your workspace. Support for long working sessions.',c.id,2,10925,19,5,b.id,0,'DD-CHR-08' FROM categories c JOIN brands b WHERE c.name='Chairs' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Woven mesh' FROM products WHERE sku='DD-CHR-08';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 8' FROM products WHERE sku='DD-CHR-08';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CON-01','Orbit 6-Port Hub','Orbit 6-Port Hub brings considered design to your workspace. Connect your devices with ease.',c.id,3,850,5,5,b.id,1,'DD-CON-01' FROM categories c JOIN brands b WHERE c.name='Connectivity' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Interface','USB-C' FROM products WHERE sku='DD-CON-01';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 1' FROM products WHERE sku='DD-CON-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-CON-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-CON-01';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CON-02','Vector Dock Station','Vector Dock Station brings considered design to your workspace. Connect your devices with ease.',c.id,3,920,8,5,b.id,0,'DD-CON-02' FROM categories c JOIN brands b WHERE c.name='Connectivity' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Interface','USB-C' FROM products WHERE sku='DD-CON-02';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 2' FROM products WHERE sku='DD-CON-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-CON-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-CON-02';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CON-03','Field USB Adapter','Field USB Adapter brings considered design to your workspace. Connect your devices with ease.',c.id,3,990,11,5,b.id,0,'DD-CON-03' FROM categories c JOIN brands b WHERE c.name='Connectivity' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Interface','USB-C' FROM products WHERE sku='DD-CON-03';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 3' FROM products WHERE sku='DD-CON-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-CON-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-CON-03';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CON-04','Atlas Display Dock','Atlas Display Dock brings considered design to your workspace. Connect your devices with ease.',c.id,3,1060,14,5,b.id,1,'DD-CON-04' FROM categories c JOIN brands b WHERE c.name='Connectivity' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Interface','USB-C' FROM products WHERE sku='DD-CON-04';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 4' FROM products WHERE sku='DD-CON-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-CON-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-CON-04';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CON-05','Slate Travel Hub','Slate Travel Hub brings considered design to your workspace. Connect your devices with ease.',c.id,3,1130,17,5,b.id,0,'DD-CON-05' FROM categories c JOIN brands b WHERE c.name='Connectivity' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Interface','USB-C' FROM products WHERE sku='DD-CON-05';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 5' FROM products WHERE sku='DD-CON-05';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CON-06','Arc Ethernet Adapter','Arc Ethernet Adapter brings considered design to your workspace. Connect your devices with ease.',c.id,3,1200,20,5,b.id,0,'DD-CON-06' FROM categories c JOIN brands b WHERE c.name='Connectivity' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Interface','USB-C' FROM products WHERE sku='DD-CON-06';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 6' FROM products WHERE sku='DD-CON-06';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CON-07','Studio 8-Port Dock','Studio 8-Port Dock brings considered design to your workspace. Connect your devices with ease.',c.id,3,1270,23,5,b.id,0,'DD-CON-07' FROM categories c JOIN brands b WHERE c.name='Connectivity' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Interface','USB-C' FROM products WHERE sku='DD-CON-07';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 7' FROM products WHERE sku='DD-CON-07';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-CON-08','Mono Card Reader','Mono Card Reader brings considered design to your workspace. Connect your devices with ease.',c.id,3,1340,26,5,b.id,0,'DD-CON-08' FROM categories c JOIN brands b WHERE c.name='Connectivity' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Interface','USB-C' FROM products WHERE sku='DD-CON-08';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 8' FROM products WHERE sku='DD-CON-08';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-PWR-01','Pulse 65W Charger','Pulse 65W Charger brings considered design to your workspace. Reliable power across your desk.',c.id,3,720,12,5,b.id,1,'DD-PWR-01' FROM categories c JOIN brands b WHERE c.name='Power' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Input','USB-C' FROM products WHERE sku='DD-PWR-01';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 1' FROM products WHERE sku='DD-PWR-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-PWR-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-PWR-01';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-PWR-02','Atlas 100W Charger','Atlas 100W Charger brings considered design to your workspace. Reliable power across your desk.',c.id,3,780,15,5,b.id,0,'DD-PWR-02' FROM categories c JOIN brands b WHERE c.name='Power' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Input','USB-C' FROM products WHERE sku='DD-PWR-02';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 2' FROM products WHERE sku='DD-PWR-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-PWR-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-PWR-02';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-PWR-03','Field Power Strip','Field Power Strip brings considered design to your workspace. Reliable power across your desk.',c.id,3,840,18,5,b.id,0,'DD-PWR-03' FROM categories c JOIN brands b WHERE c.name='Power' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Input','USB-C' FROM products WHERE sku='DD-PWR-03';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 3' FROM products WHERE sku='DD-PWR-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-PWR-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-PWR-03';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-PWR-04','Orbit Charge Pad','Orbit Charge Pad brings considered design to your workspace. Reliable power across your desk.',c.id,3,900,21,5,b.id,0,'DD-PWR-04' FROM categories c JOIN brands b WHERE c.name='Power' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Input','USB-C' FROM products WHERE sku='DD-PWR-04';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 4' FROM products WHERE sku='DD-PWR-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-PWR-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-PWR-04';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-PWR-05','Slate Dual Charger','Slate Dual Charger brings considered design to your workspace. Reliable power across your desk.',c.id,3,960,24,5,b.id,0,'DD-PWR-05' FROM categories c JOIN brands b WHERE c.name='Power' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Input','USB-C' FROM products WHERE sku='DD-PWR-05';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 5' FROM products WHERE sku='DD-PWR-05';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-PWR-06','Arc Desk Power Hub','Arc Desk Power Hub brings considered design to your workspace. Reliable power across your desk.',c.id,3,1020,27,5,b.id,0,'DD-PWR-06' FROM categories c JOIN brands b WHERE c.name='Power' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Input','USB-C' FROM products WHERE sku='DD-PWR-06';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 6' FROM products WHERE sku='DD-PWR-06';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-PWR-07','Studio Travel Charger','Studio Travel Charger brings considered design to your workspace. Reliable power across your desk.',c.id,3,1080,6,5,b.id,0,'DD-PWR-07' FROM categories c JOIN brands b WHERE c.name='Power' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Input','USB-C' FROM products WHERE sku='DD-PWR-07';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 7' FROM products WHERE sku='DD-PWR-07';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-PWR-08','Vector Battery Pack','Vector Battery Pack brings considered design to your workspace. Reliable power across your desk.',c.id,3,1140,9,5,b.id,0,'DD-PWR-08' FROM categories c JOIN brands b WHERE c.name='Power' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Input','USB-C' FROM products WHERE sku='DD-PWR-08';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 8' FROM products WHERE sku='DD-PWR-08';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STR-01','Grid Storage Box','Grid Storage Box brings considered design to your workspace. Keep files and equipment close.',c.id,2,490,19,5,b.id,1,'DD-STR-01' FROM categories c JOIN brands b WHERE c.name='Storage' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Matte finish' FROM products WHERE sku='DD-STR-01';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 1' FROM products WHERE sku='DD-STR-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-STR-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-STR-01';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STR-02','Field Desktop Drawer','Field Desktop Drawer brings considered design to your workspace. Keep files and equipment close.',c.id,2,535,22,5,b.id,0,'DD-STR-02' FROM categories c JOIN brands b WHERE c.name='Storage' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Matte finish' FROM products WHERE sku='DD-STR-02';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 2' FROM products WHERE sku='DD-STR-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-STR-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-STR-02';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STR-03','Atlas File Rack','Atlas File Rack brings considered design to your workspace. Keep files and equipment close.',c.id,2,580,25,5,b.id,0,'DD-STR-03' FROM categories c JOIN brands b WHERE c.name='Storage' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Matte finish' FROM products WHERE sku='DD-STR-03';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 3' FROM products WHERE sku='DD-STR-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-STR-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-STR-03';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STR-04','Slate Accessory Box','Slate Accessory Box brings considered design to your workspace. Keep files and equipment close.',c.id,2,625,4,5,b.id,0,'DD-STR-04' FROM categories c JOIN brands b WHERE c.name='Storage' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Matte finish' FROM products WHERE sku='DD-STR-04';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 4' FROM products WHERE sku='DD-STR-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-STR-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-STR-04';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STR-05','Studio Cable Case','Studio Cable Case brings considered design to your workspace. Keep files and equipment close.',c.id,2,670,7,5,b.id,0,'DD-STR-05' FROM categories c JOIN brands b WHERE c.name='Storage' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Matte finish' FROM products WHERE sku='DD-STR-05';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 5' FROM products WHERE sku='DD-STR-05';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STR-06','Orbit Storage Tray','Orbit Storage Tray brings considered design to your workspace. Keep files and equipment close.',c.id,2,715,10,5,b.id,0,'DD-STR-06' FROM categories c JOIN brands b WHERE c.name='Storage' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Matte finish' FROM products WHERE sku='DD-STR-06';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 6' FROM products WHERE sku='DD-STR-06';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STR-07','Arc Modular Drawer','Arc Modular Drawer brings considered design to your workspace. Keep files and equipment close.',c.id,2,760,13,5,b.id,0,'DD-STR-07' FROM categories c JOIN brands b WHERE c.name='Storage' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Matte finish' FROM products WHERE sku='DD-STR-07';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 7' FROM products WHERE sku='DD-STR-07';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STR-08','Mono File Holder','Mono File Holder brings considered design to your workspace. Keep files and equipment close.',c.id,2,805,16,5,b.id,0,'DD-STR-08' FROM categories c JOIN brands b WHERE c.name='Storage' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Finish','Matte finish' FROM products WHERE sku='DD-STR-08';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 8' FROM products WHERE sku='DD-STR-08';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STA-01','Field Daily Notebook','Field Daily Notebook brings considered design to your workspace. Thoughtful tools for notes and plans.',c.id,2,190,26,5,b.id,1,'DD-STA-01' FROM categories c JOIN brands b WHERE c.name='Stationery' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Recycled paper' FROM products WHERE sku='DD-STA-01';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 1' FROM products WHERE sku='DD-STA-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-STA-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-STA-01';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STA-02','Studio Grid Journal','Studio Grid Journal brings considered design to your workspace. Thoughtful tools for notes and plans.',c.id,2,235,5,5,b.id,0,'DD-STA-02' FROM categories c JOIN brands b WHERE c.name='Stationery' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Recycled paper' FROM products WHERE sku='DD-STA-02';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 2' FROM products WHERE sku='DD-STA-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-STA-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-STA-02';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STA-03','Atlas Project Pad','Atlas Project Pad brings considered design to your workspace. Thoughtful tools for notes and plans.',c.id,2,280,8,5,b.id,0,'DD-STA-03' FROM categories c JOIN brands b WHERE c.name='Stationery' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Recycled paper' FROM products WHERE sku='DD-STA-03';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 3' FROM products WHERE sku='DD-STA-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-STA-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-STA-03';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STA-04','Slate Weekly Planner','Slate Weekly Planner brings considered design to your workspace. Thoughtful tools for notes and plans.',c.id,2,325,11,5,b.id,0,'DD-STA-04' FROM categories c JOIN brands b WHERE c.name='Stationery' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Recycled paper' FROM products WHERE sku='DD-STA-04';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 4' FROM products WHERE sku='DD-STA-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-STA-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-STA-04';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STA-05','Orbit Sketch Book','Orbit Sketch Book brings considered design to your workspace. Thoughtful tools for notes and plans.',c.id,2,370,14,5,b.id,0,'DD-STA-05' FROM categories c JOIN brands b WHERE c.name='Stationery' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Recycled paper' FROM products WHERE sku='DD-STA-05';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 5' FROM products WHERE sku='DD-STA-05';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STA-06','Arc Meeting Notes','Arc Meeting Notes brings considered design to your workspace. Thoughtful tools for notes and plans.',c.id,2,415,17,5,b.id,0,'DD-STA-06' FROM categories c JOIN brands b WHERE c.name='Stationery' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Recycled paper' FROM products WHERE sku='DD-STA-06';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 6' FROM products WHERE sku='DD-STA-06';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STA-07','Mono Index Set','Mono Index Set brings considered design to your workspace. Thoughtful tools for notes and plans.',c.id,2,460,20,5,b.id,0,'DD-STA-07' FROM categories c JOIN brands b WHERE c.name='Stationery' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Recycled paper' FROM products WHERE sku='DD-STA-07';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 7' FROM products WHERE sku='DD-STA-07';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STA-08','Vector Desk Pad','Vector Desk Pad brings considered design to your workspace. Thoughtful tools for notes and plans.',c.id,2,505,23,5,b.id,0,'DD-STA-08' FROM categories c JOIN brands b WHERE c.name='Stationery' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Recycled paper' FROM products WHERE sku='DD-STA-08';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 8' FROM products WHERE sku='DD-STA-08';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STD-01','Elevate Laptop Stand','Elevate Laptop Stand brings considered design to your workspace. Raise your screen to a better angle.',c.id,2,740,9,5,b.id,1,'DD-STD-01' FROM categories c JOIN brands b WHERE c.name='Laptop Stands' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Aluminum' FROM products WHERE sku='DD-STD-01';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 1' FROM products WHERE sku='DD-STD-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-STD-01';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-STD-01';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STD-02','Fold Travel Riser','Fold Travel Riser brings considered design to your workspace. Raise your screen to a better angle.',c.id,2,801,12,5,b.id,0,'DD-STD-02' FROM categories c JOIN brands b WHERE c.name='Laptop Stands' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Aluminum' FROM products WHERE sku='DD-STD-02';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 2' FROM products WHERE sku='DD-STD-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-STD-02';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-STD-02';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STD-03','Frame Studio Stand','Frame Studio Stand brings considered design to your workspace. Raise your screen to a better angle.',c.id,2,862,15,5,b.id,0,'DD-STD-03' FROM categories c JOIN brands b WHERE c.name='Laptop Stands' AND b.name='Form & Field';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Aluminum' FROM products WHERE sku='DD-STD-03';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 3' FROM products WHERE sku='DD-STD-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-STD-03';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-STD-03';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STD-04','Arc Adjustable Stand','Arc Adjustable Stand brings considered design to your workspace. Raise your screen to a better angle.',c.id,2,923,18,5,b.id,0,'DD-STD-04' FROM categories c JOIN brands b WHERE c.name='Laptop Stands' AND b.name='Orbit Office';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Aluminum' FROM products WHERE sku='DD-STD-04';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 4' FROM products WHERE sku='DD-STD-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,4,'A useful addition to my workspace.' FROM users u JOIN products p WHERE u.email='mariam@deskdock.test' AND p.sku='DD-STD-04';
INSERT INTO product_reviews(user_id,product_id,rating,review_text) SELECT u.id,p.id,5,'Thoughtful finish and easy to set up.' FROM users u JOIN products p WHERE u.email='omar@deskdock.test' AND p.sku='DD-STD-04';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STD-05','Field Vent Stand','Field Vent Stand brings considered design to your workspace. Raise your screen to a better angle.',c.id,2,984,21,5,b.id,0,'DD-STD-05' FROM categories c JOIN brands b WHERE c.name='Laptop Stands' AND b.name='Northline';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Aluminum' FROM products WHERE sku='DD-STD-05';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 5' FROM products WHERE sku='DD-STD-05';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STD-06','Slate Desktop Riser','Slate Desktop Riser brings considered design to your workspace. Raise your screen to a better angle.',c.id,2,1045,24,5,b.id,0,'DD-STD-06' FROM categories c JOIN brands b WHERE c.name='Laptop Stands' AND b.name='Modo Studio';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Aluminum' FROM products WHERE sku='DD-STD-06';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 6' FROM products WHERE sku='DD-STD-06';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STD-07','Orbit Fold Stand','Orbit Fold Stand brings considered design to your workspace. Raise your screen to a better angle.',c.id,2,1106,27,5,b.id,0,'DD-STD-07' FROM categories c JOIN brands b WHERE c.name='Laptop Stands' AND b.name='Sora Supply';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Aluminum' FROM products WHERE sku='DD-STD-07';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 7' FROM products WHERE sku='DD-STD-07';
INSERT INTO products(sku,name,description,category_id,supplier_id,price,stock,reorder_level,brand_id,featured,image_key) SELECT 'DD-STD-08','Atlas Dual Riser','Atlas Dual Riser brings considered design to your workspace. Raise your screen to a better angle.',c.id,2,1167,6,5,b.id,0,'DD-STD-08' FROM categories c JOIN brands b WHERE c.name='Laptop Stands' AND b.name='Aster Works';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Material','Aluminum' FROM products WHERE sku='DD-STD-08';
INSERT INTO product_specs(product_id,spec_name,spec_value) SELECT id,'Collection','Series 8' FROM products WHERE sku='DD-STD-08';
UPDATE products SET image_key='L-101',featured=1 WHERE sku='L-101';
UPDATE products SET image_key='L-102',featured=1 WHERE sku='L-102';
UPDATE products SET image_key='O-201',featured=1 WHERE sku='O-201';
UPDATE products SET image_key='O-202',featured=1 WHERE sku='O-202';
UPDATE products SET image_key='A-301',featured=1 WHERE sku='A-301';
UPDATE products SET image_key='A-302',featured=1 WHERE sku='A-302';
UPDATE products SET image_key='A-303',featured=1 WHERE sku='A-303';
UPDATE products SET image_key='L-103',featured=1 WHERE sku='L-103';
UPDATE products SET category_id=(SELECT id FROM categories WHERE name='Connectivity') WHERE sku='A-301';
UPDATE products SET category_id=(SELECT id FROM categories WHERE name='Mice') WHERE sku='A-303';
UPDATE products SET brand_id=(SELECT id FROM brands WHERE name='Form & Field') WHERE image_key IN ('L-101','L-102','O-201','O-202','A-301','A-302','A-303','L-103');
