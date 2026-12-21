USE deskdock_python;
-- Demo accounts share the password: password
INSERT INTO users (id,name,email,password_hash,role,address) VALUES
(1,'Store Admin','admin@deskdock.test','scrypt:32768:8:1$TcQIQn8qKvWDQW4M$441a6529a32f29c70b9762771e9fa643e376a9330964597562f013b9d0c72931cb1cf27b732d487a57ff7c3a19df31f35bea918585845ef3384186870b39ce12','admin','Alexandria'),
(2,'Mariam Ali','mariam@deskdock.test','scrypt:32768:8:1$TcQIQn8qKvWDQW4M$441a6529a32f29c70b9762771e9fa643e376a9330964597562f013b9d0c72931cb1cf27b732d487a57ff7c3a19df31f35bea918585845ef3384186870b39ce12','customer','12 Sea Street, Alexandria'),
(3,'Omar Hassan','omar@deskdock.test','scrypt:32768:8:1$TcQIQn8qKvWDQW4M$441a6529a32f29c70b9762771e9fa643e376a9330964597562f013b9d0c72931cb1cf27b732d487a57ff7c3a19df31f35bea918585845ef3384186870b39ce12','customer','8 Garden Street, Cairo'),
(4,'Nour Adel','nour@deskdock.test','scrypt:32768:8:1$TcQIQn8qKvWDQW4M$441a6529a32f29c70b9762771e9fa643e376a9330964597562f013b9d0c72931cb1cf27b732d487a57ff7c3a19df31f35bea918585845ef3384186870b39ce12','customer','4 Palm Street, Giza');
INSERT INTO categories (id,name) VALUES (1,'Lighting'),(2,'Organization'),(3,'Accessories');
INSERT INTO suppliers (id,name,contact) VALUES
(1,'Nile Lighting','orders@nile-lighting.test'),
(2,'Cedar Works','orders@cedar-works.test'),
(3,'Circuit Supply','orders@circuit-supply.test');
INSERT INTO products (id,sku,name,description,category_id,supplier_id,price,stock,reorder_level) VALUES
(1,'L-101','Arc Desk Lamp','Adjustable warm-light lamp with a compact base.',1,1,850,14,5),
(2,'L-102','Monitor Light Bar','Dimmable light bar for a focused workspace.',1,1,1200,4,5),
(3,'O-201','Oak Desk Shelf','Raised wooden shelf with room for notebooks.',2,2,980,9,4),
(4,'O-202','Cable Tray','Under-desk tray for organizing cables.',2,2,320,3,5),
(5,'A-301','USB-C Hub','Four-port hub for everyday desk connections.',3,3,750,12,5),
(6,'A-302','Wrist Rest','Soft keyboard support with a washable cover.',3,2,270,0,4),
(7,'A-303','Wireless Mouse','Compact rechargeable mouse.',3,3,560,8,4),
(8,'L-103','Reading Light','Clip-on light for books and notes.',1,1,390,6,3);
INSERT INTO promos (id,code,percent_off,starts_on,ends_on,active) VALUES
(1,'WELCOME10',10,'2020-01-01','2099-12-31',TRUE),
(2,'DESK15',15,'2020-01-01','2099-12-31',TRUE),
(3,'OLD20',20,'2020-01-01','2021-12-31',FALSE);
INSERT INTO supplier_orders (id,supplier_id) VALUES (1,1),(2,2),(3,3);
INSERT INTO supplier_order_items VALUES (1,2,10,720),(2,6,15,150),(3,5,8,430);
UPDATE supplier_orders SET status='received' WHERE id=3;
INSERT INTO customer_orders (id,user_id,promo_id,discount_amount,shipping_address,payment_method,status,created_at) VALUES
(1,2,1,85,'12 Sea Street, Alexandria','cash_on_delivery','delivered','2026-11-10 10:00:00'),
(2,3,NULL,0,'8 Garden Street, Cairo','demo_card','shipped','2026-11-14 12:00:00'),
(3,2,2,147,'12 Sea Street, Alexandria','demo_card','placed','2026-12-02 09:00:00'),
(4,4,NULL,0,'4 Palm Street, Giza','cash_on_delivery','delivered','2026-12-06 14:00:00');
INSERT INTO order_items VALUES (1,1,1,850),(2,5,2,750),(3,3,1,980),(4,7,1,560),(4,4,2,320);
INSERT INTO cart_items VALUES (3,8,1);
