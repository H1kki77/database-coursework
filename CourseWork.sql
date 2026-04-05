CREATE SCHEMA CTK;
SET SEARCH_PATH TO CTK;

CREATE TABLE Vehicle_Category(
    category_id serial PRIMARY KEY,
    code varchar (10) not null unique,
    description varchar(255)
);

CREATE TABLE Vehicle_Model(
    model_id serial PRIMARY KEY,
    brand_name varchar (50) NOT NULL ,
    model_name varchar (50) NOT NULL ,
    category_id int NOT NULL REFERENCES Vehicle_Category (category_id) on DELETE CASCADE
);

CREATE TABLE Fault_Group (
    group_id serial PRIMARY KEY ,
    group_name VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE Fault_Dictionary(
    fault_id serial PRIMARY KEY ,
    fault_code varchar(200) NOT NULL UNIQUE ,
    description text NOT NULL ,
    critical_level varchar (20) CHECK ( critical_level in ('Незначна','Значна','Небезпечна')),
    group_id int NOT NULL REFERENCES Fault_Group(group_id)
);

CREATE TABLE Service(
    service_id serial PRIMARY KEY ,
    service_name varchar (100) NOT NULL ,
    price decimal (10, 2) NOT NULL CHECK ( price>=0 ),
    duration_min int CHECK ( duration_min > 0 )
);

CREATE TABLE Post(
    post_id serial PRIMARY KEY ,
    post_number VARCHAR(20) NOT NULL UNIQUE ,
    equipment_list text
);

CREATE TABLE Employee(
    employee_id serial PRIMARY KEY ,
    last_name varchar(50) NOT NULL ,
    first_name varchar(50) NOT NULL ,
    middle_name varchar(50) NOT NULL ,
    position varchar (50) NOT NULL ,
    certificate_num varchar (50) UNIQUE
);

CREATE TABLE Client(
    client_id serial PRIMARY KEY ,
    last_name varchar (50) NOT NULL ,
    first_name varchar(50) NOT NULL ,
    middle_name varchar(50) NOT NULL ,
    phone varchar(20) NOT NULL ,
    driver_license varchar (50) UNIQUE ,
    city varchar (50) ,
    street varchar (50) ,
    house_num varchar(20),
    is_legal_entity boolean DEFAULT FALSE
);

CREATE TABLE Vehicle(
    vehicle_id serial PRIMARY KEY ,
    vin_code varchar(17) UNIQUE NOT NULL ,
    reg_number varchar (20) NOT NULL ,
    fuel_type varchar (20) NOT NULL ,
    model_id int NOT NULL REFERENCES Vehicle_Model (model_id),
    client_id int NOT NULL REFERENCES Client(client_id)
);

CREATE TABLE Client_Order(
    client_order_id serial PRIMARY KEY ,
    created_at timestamp DEFAULT current_timestamp,
    total_price decimal (10,2) DEFAULT 0 CHECK ( total_price >= 0 ),
    status varchar(20) CHECK ( status IN ('Новий','Оплачено','Завершено','Скасовано')) DEFAULT 'Новий',
    client_id int NOT NULL REFERENCES Client(client_id)
);

CREATE TABLE Order_Services (
    client_order_id int REFERENCES Client_Order (client_order_id) ON DELETE CASCADE ,
    service_id int REFERENCES Service (service_id),
    PRIMARY KEY (client_order_id, service_id)
);

CREATE TABLE Protocol(
    protocol_id serial PRIMARY KEY ,
    check_date timestamp DEFAULT current_timestamp,
    odometer_reading int CHECK ( odometer_reading>=0 ),
    result_verdict varchar (20) CHECK ( result_verdict IN ('Позитивний','Негативний')),
    notes TEXT,
    client_order_id int NOT NULL REFERENCES Client_Order (client_order_id),
    vehicle_id int NOT NULL REFERENCES Vehicle(vehicle_id),
    employee_id int NOT NULL REFERENCES Employee(employee_id),
    post_id int NOT NULL REFERENCES Post (post_id)
);

CREATE TABLE Protocol_Faults (
    protocol_id int REFERENCES Protocol(protocol_id) ON DELETE CASCADE ,
    fault_id int REFERENCES Fault_Dictionary (fault_id),
    PRIMARY KEY (protocol_id, fault_id)
);



--roles
CREATE ROLE admin WITH LOGIN PASSWORD 'admin';
GRANT ALL PRIVILEGES ON DATABASE "inspectioncenter_db" TO admin;
GRANT ALL PRIVILEGES ON SCHEMA CTK TO admin;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA CTK TO admin;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA CTK TO admin;

CREATE ROLE director WITH LOGIN PASSWORD 'director';
GRANT USAGE ON SCHEMA CTK TO director;
GRANT INSERT, UPDATE, DELETE ON TABLE ctk.service, ctk.vehicle_model, ctk.fault_dictionary TO director;
GRANT SELECT ON ALL TABLES IN SCHEMA CTK TO director;

CREATE ROLE manager WITH LOGIN PASSWORD 'manager';
GRANT USAGE ON SCHEMA CTK TO manager;
GRANT SELECT ON ALL TABLES IN SCHEMA CTK TO manager;
GRANT INSERT, UPDATE ON TABLE CTK.Client, CTK.Vehicle, CTK.Client_Order, CTK.Order_Services TO manager;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA CTK TO manager;

CREATE ROLE expert WITH LOGIN PASSWORD 'expert';
GRANT USAGE ON SCHEMA CTK TO expert;
GRANT SELECT ON TABLE CTK.Vehicle, CTK.Vehicle_Model, CTK.Fault_Dictionary TO expert;
GRANT INSERT, UPDATE ON TABLE CTK.Protocol, CTK.Protocol_Faults TO expert;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA CTK TO expert;

--запити
--1
SELECT
    Client.last_name || ' ' || Client.first_name AS Client_Name,
    Client.phone,
    Vehicle_Model.brand_name || ' ' || Vehicle_Model.model_name AS Car,
    Vehicle.reg_number
FROM Vehicle
         JOIN Client ON Vehicle.client_id = Client.client_id
         JOIN Vehicle_Model ON Vehicle.model_id = Vehicle_Model.model_id
LIMIT 25;

--2
SELECT
    Client_Order.client_order_id,
    Client_Order.created_at,
    Client_Order.status,
    Client.last_name AS Client
FROM Client_Order
JOIN Client ON Client_Order.client_id = Client.client_id
WHERE Client_Order.status IN ('Новий', 'Оплачено')
ORDER BY Client_Order.created_at DESC
LIMIT 25;

--3
SELECT
    Client_Order.client_order_id,
    Client_Order.created_at,
    Client_Order.status,
    Client.last_name AS Client,
    COUNT(Order_Services.service_id) AS Service_Count,
    COALESCE(SUM(Service.price), 0) AS Price_List_Sum,
    Client_Order.total_price
FROM Client_Order
         JOIN Client ON Client_Order.client_id = Client.client_id
         LEFT JOIN Order_Services ON Client_Order.client_order_id = Order_Services.client_order_id
         LEFT JOIN Service ON Order_Services.service_id = Service.service_id
GROUP BY
    Client_Order.client_order_id,
    Client_Order.created_at,
    Client_Order.status,
    Client.last_name,
    Client_Order.total_price
ORDER BY Client_Order.created_at DESC
LIMIT 25;

--4
SELECT
    Client_Order.client_order_id,
    Client_Order.created_at,
    Client_Order.status,
    Client.last_name AS Client
FROM Client_Order
         JOIN Client ON Client_Order.client_id = Client.client_id
         LEFT JOIN Order_Services ON Client_Order.client_order_id = Order_Services.client_order_id
WHERE Order_Services.client_order_id IS NULL
ORDER BY Client_Order.created_at DESC;

--5
SELECT
    Service.service_id,
    Service.service_name,
    Service.price,
    COUNT(Order_Services.client_order_id) AS Times_Added
FROM Service
         LEFT JOIN Order_Services ON Service.service_id = Order_Services.service_id
GROUP BY
    Service.service_id,
    Service.service_name,
    Service.price
ORDER BY Times_Added DESC, Service.service_id ASC;

--6
SELECT
    Protocol.protocol_id,
    Protocol.check_date,
    coalesce(Protocol.result_verdict, 'В процесі') as result_verdict,
    Vehicle.reg_number,
    Vehicle.vin_code,
    Vehicle_Model.brand_name,
    Vehicle_Model.model_name,
    Client.last_name AS Client,
    Employee.last_name AS Expert,
    Post.post_number
FROM Protocol
         JOIN Vehicle ON Protocol.vehicle_id = Vehicle.vehicle_id
         JOIN Vehicle_Model ON Vehicle.model_id = Vehicle_Model.model_id
         JOIN Client_Order ON Protocol.client_order_id = Client_Order.client_order_id
         JOIN Client ON Client_Order.client_id = Client.client_id
         JOIN Employee ON Protocol.employee_id = Employee.employee_id
         JOIN Post ON Protocol.post_id = Post.post_id
ORDER BY Protocol.check_date DESC
LIMIT 25;

--7
SELECT
    Client_Order.client_order_id,
    Client_Order.created_at,
    Client_Order.status,
    Client.last_name AS Client,
    COALESCE(SUM(Service.price), 0) AS Order_Revenue
FROM Client_Order
         JOIN Client ON Client_Order.client_id = Client.client_id
         LEFT JOIN Order_Services ON Client_Order.client_order_id = Order_Services.client_order_id
         LEFT JOIN Service ON Order_Services.service_id = Service.service_id
WHERE Client_Order.status IN ('Оплачено', 'Завершено')
GROUP BY
    Client_Order.client_order_id,
    Client_Order.created_at,
    Client_Order.status,
    Client.last_name
ORDER BY Order_Revenue DESC
LIMIT 25;

--8
SELECT
    Client.client_id,
    Client.last_name AS Client,
    COUNT(Client_Order.client_order_id) AS Orders_Count
FROM Client
         LEFT JOIN Client_Order ON Client.client_id = Client_Order.client_id
GROUP BY
    Client.client_id,
    Client.last_name
ORDER BY Orders_Count DESC, Client.client_id ASC
LIMIT 25;

--9
SELECT
    Employee.employee_id,
    Employee.last_name AS Expert,
    Employee.position,
    COUNT(Protocol.protocol_id) AS Protocols_Count
FROM Employee
         LEFT JOIN Protocol ON Employee.employee_id = Protocol.employee_id
GROUP BY
    Employee.employee_id,
    Employee.last_name,
    Employee.position
ORDER BY Protocols_Count DESC, Employee.employee_id ASC
LIMIT 25;

--10
SELECT
    Post.post_number,
    COUNT(Protocol.protocol_id) AS Inspections_Count
FROM Post
         LEFT JOIN Protocol ON Post.post_id = Protocol.post_id
GROUP BY Post.post_number
ORDER BY Inspections_Count DESC, Post.post_number ASC
LIMIT 25;

--11
SELECT
    Client.client_id,
    Client.last_name AS Client,
    Client.phone
FROM Client
WHERE EXISTS (
    SELECT 1
    FROM Client_Order
    WHERE Client_Order.client_id = Client.client_id
      AND Client_Order.status IN ('Новий', 'Оплачено')
)
ORDER BY Client.client_id ASC
LIMIT 25;

--12
SELECT
    Client.client_id,
    Client.last_name AS Client,
    COUNT(Client_Order.client_order_id) AS Orders_Count
FROM Client
         JOIN Client_Order ON Client.client_id = Client_Order.client_id
WHERE Client.is_legal_entity = TRUE
GROUP BY
    Client.client_id,
    Client.last_name
ORDER BY Orders_Count DESC, Client.client_id ASC
LIMIT 25;

--13
SELECT
    Vehicle_Category.code AS Category_Code,
    Vehicle_Category.description AS Category_Description,
    COUNT(Vehicle.vehicle_id) AS Vehicles_Count
FROM Vehicle_Category
         JOIN Vehicle_Model ON Vehicle_Category.category_id = Vehicle_Model.category_id
         JOIN Vehicle ON Vehicle_Model.model_id = Vehicle.model_id
GROUP BY
    Vehicle_Category.code,
    Vehicle_Category.description
ORDER BY Vehicles_Count DESC, Vehicle_Category.code ASC
LIMIT 25;


--14
SELECT
    Vehicle_Model.brand_name,
    Vehicle_Model.model_name,
    COUNT(Vehicle.vehicle_id) AS Vehicles_Count
FROM Vehicle_Model
         JOIN Vehicle ON Vehicle_Model.model_id = Vehicle.model_id
GROUP BY
    Vehicle_Model.brand_name,
    Vehicle_Model.model_name
ORDER BY Vehicles_Count DESC, Vehicle_Model.brand_name ASC
LIMIT 25;

--15
SELECT
    Service.service_name,
    Service.price,
    COUNT(Order_Services.client_order_id) AS Usage_Count
FROM Service
         JOIN Order_Services ON Service.service_id = Order_Services.service_id
GROUP BY
    Service.service_name,
    Service.price
ORDER BY Usage_Count DESC, Service.service_name ASC
LIMIT 25;

--16
SELECT
    ROUND(AVG(Service.price), 2) AS Average_Service_Price
FROM Service
         JOIN Order_Services ON Service.service_id = Order_Services.service_id;

--17
SELECT
    DATE_TRUNC('month', Client_Order.created_at) AS Order_Month,
    COUNT(Client_Order.client_order_id) AS Orders_Count
FROM Client_Order
GROUP BY DATE_TRUNC('month', Client_Order.created_at)
ORDER BY Order_Month DESC
LIMIT 25;

--18
SELECT
    Client.client_id,
    Client.last_name AS Client,
    COUNT(Client_Order.client_order_id) AS Orders_Count
FROM Client
         JOIN Client_Order ON Client.client_id = Client_Order.client_id
GROUP BY
    Client.client_id,
    Client.last_name
HAVING COUNT(Client_Order.client_order_id) > 1
ORDER BY Orders_Count DESC, Client.client_id ASC
LIMIT 25;

--19
SELECT
    ROUND(AVG(Client_Order.total_price), 2) AS Average_Order_Price
FROM Client_Order
WHERE Client_Order.status IN ('Оплачено', 'Завершено');

--20
SELECT
    Employee.employee_id,
    Employee.last_name AS Expert,
    COUNT(Protocol.protocol_id) AS Total_Protocols,
    SUM(CASE WHEN Protocol.result_verdict = 'Позитивний' THEN 1 ELSE 0 END) AS Positive_Count,
    SUM(CASE WHEN Protocol.result_verdict = 'Негативний' THEN 1 ELSE 0 END) AS Negative_Count
FROM Employee
         JOIN Protocol ON Employee.employee_id = Protocol.employee_id
GROUP BY
    Employee.employee_id,
    Employee.last_name
ORDER BY Total_Protocols DESC, Employee.employee_id ASC
LIMIT 25;

--
SELECT
    c.last_name || ' ' || LEFT(c.first_name, 1) || '.' AS "Клієнт",
    m.brand_name || ' ' || m.model_name AS "Автомобіль",
    TO_CHAR(co.created_at, 'DD.MM.YYYY') AS "Дата",
    co.status AS "Статус",
    co.total_price || ' грн' AS "Вартість"
FROM CTK.Client_Order co
         JOIN CTK.Client c ON co.client_id = c.client_id
         JOIN CTK.Vehicle v ON v.client_id = c.client_id
         JOIN CTK.Vehicle_Model m ON v.model_id = m.model_id
WHERE co.total_price > 0  -- Показуємо тільки замовлення з грошима
ORDER BY co.created_at DESC
LIMIT 7;


--представлення, VIEW
--1
DROP VIEW IF EXISTS View_Protocol_Details CASCADE;
CREATE OR REPLACE VIEW View_Protocol_Details AS
SELECT
    Protocol.protocol_id,
    Protocol.check_date,
    Protocol.result_verdict,
    Protocol.odometer_reading,
    Vehicle.vin_code,
    Vehicle.reg_number,
    Vehicle_Model.brand_name || ' ' || Vehicle_Model.model_name AS full_car_name,
    Client.last_name || ' ' || Client.first_name || ' ' || Client.middle_name AS client_name,
    Employee.last_name || ' ' || Employee.first_name || ' ' || Employee.middle_name AS expert_name,
    Employee.certificate_num
FROM protocol
JOIN Vehicle ON Vehicle.vehicle_id=Protocol.vehicle_id
JOIN Vehicle_Model ON Vehicle.model_id=Vehicle_Model.model_id
JOIN Client_Order ON protocol.client_order_id = Client_Order.client_order_id
JOIN Client ON Client_Order.client_id=Client.client_id
JOIN Employee ON Protocol.employee_id=Employee.employee_id;

--
SELECT
    protocol_id,
    check_date,
    result_verdict,
    full_car_name,
    client_name
FROM View_Protocol_Details
ORDER BY check_date DESC
LIMIT 5;

--2
DROP VIEW IF EXISTS View_Order_Financials CASCADE;
CREATE OR REPLACE VIEW View_Order_Financials AS
    SELECT
        Client_Order.client_order_id,
        Client_Order.created_at,
        Client_Order.status,
        Client.last_name || ' ' || Client.first_name || ' ' || Client.middle_name AS client_full_name,
        count(Order_Services.service_id) AS service_count,
        Client_Order.total_price
FROM Client_Order
JOIN Client ON Client.client_id=Client_Order.client_id
LEFT JOIN Order_Services ON Client_Order.client_order_id=Order_Services.client_order_id
GROUP BY
    Client_Order.client_order_id,
    Client_Order.created_at,
    Client_Order.status,
    Client.last_name,
    Client.first_name,
    Client.middle_name,
    Client_Order.total_price;

--
SELECT * FROM View_Order_Financials
WHERE status = 'Оплачено'
ORDER BY total_price DESC
LIMIT 5;



--4
DROP VIEW IF EXISTS View_Fault_Statistics CASCADE;
CREATE OR REPLACE VIEW View_Fault_Statistics AS
    SELECT
        Fault_Dictionary.fault_code,
        Fault_Dictionary.description,
        Fault_Dictionary.critical_level,
        Fault_Group.group_name,
        count(Protocol_Faults.protocol_id) AS detection_count
FROM Fault_Dictionary
JOIN Fault_Group ON Fault_Dictionary.group_id = Fault_Group.group_id
LEFT JOIN Protocol_Faults ON Fault_Dictionary.fault_id = Protocol_Faults.fault_id
GROUP BY
    Fault_Dictionary.fault_id,
    Fault_Dictionary.fault_code,
    Fault_Dictionary.description,
    Fault_Dictionary.critical_level,
    Fault_Group.group_name
ORDER BY detection_count DESC;

--
SELECT * FROM View_Fault_Statistics
WHERE detection_count > 0
ORDER BY detection_count DESC
LIMIT 5;

--індекси
--1
EXPLAIN ANALYZE SELECT * FROM Client WHERE phone = '+380501111111';

CREATE INDEX idx_client_phone ON Client(phone);
EXPLAIN ANALYZE SELECT * FROM Client WHERE phone = '+380501111111';

--2
EXPLAIN ANALYZE SELECT * FROM Protocol WHERE check_date >= '2025-01-01';

CREATE INDEX idx_protocol_date ON Protocol(check_date);
EXPLAIN ANALYZE SELECT * FROM Protocol WHERE check_date >= '2025-01-01';

--3
EXPLAIN ANALYZE SELECT * FROM Vehicle WHERE reg_number = 'AA1234AA';

CREATE INDEX idx_vehicle_reg_number ON Vehicle(reg_number);
EXPLAIN ANALYZE SELECT * FROM Vehicle WHERE reg_number = 'AA1234AA';

--4
EXPLAIN ANALYZE SELECT * FROM Client_Order WHERE status = 'Новий' AND created_at >= '2025-01-01';

CREATE INDEX idx_order_status_date ON Client_Order(status, created_at);
EXPLAIN ANALYZE SELECT * FROM Client_Order WHERE status = 'Новий' AND created_at >= '2025-01-01';

--5
EXPLAIN ANALYZE SELECT * FROM Client WHERE LOWER(last_name) = 'коваленко';

CREATE INDEX idx_client_lastname_lower ON Client(LOWER(last_name));
EXPLAIN ANALYZE SELECT * FROM Client WHERE LOWER(last_name) = 'коваленко';

--6
EXPLAIN ANALYZE SELECT * FROM Vehicle WHERE client_id = 1;

CREATE INDEX idx_vehicle_client_fk ON Vehicle(client_id);
EXPLAIN ANALYZE SELECT * FROM Vehicle WHERE client_id = 1;

-- функції
--1
DROP FUNCTION IF EXISTS calculate_order_total(integer);
CREATE OR REPLACE FUNCTION calculate_order_total(param_order_id INT)
    RETURNS DECIMAL(10,2)
    LANGUAGE plpgsql
AS $$
DECLARE
    var_total_price DECIMAL(10,2);
BEGIN
    SELECT COALESCE(SUM(Service.price), 0)
    INTO var_total_price
    FROM Order_Services
             JOIN Service ON Order_Services.service_id = Service.service_id
    WHERE Order_Services.client_order_id = param_order_id;

    RETURN var_total_price;
END;
$$;
--
SELECT 3 AS order_id, calculate_order_total(3) AS total_price;

--2
DROP FUNCTION IF EXISTS register_new_client(varchar, varchar, varchar, varchar);
CREATE OR REPLACE FUNCTION register_new_client(
    param_last_name VARCHAR,
    param_first_name VARCHAR,
    param_middle_name VARCHAR,
    param_phone VARCHAR
)
    RETURNS INT
    LANGUAGE plpgsql
AS $$
DECLARE
    var_new_id INT;
BEGIN
    INSERT INTO Client (last_name, first_name, middle_name, phone)
    VALUES (param_last_name, param_first_name, param_middle_name, param_phone)
    RETURNING client_id INTO var_new_id;

    RETURN var_new_id;
END;
$$;
--
SELECT 'Тестовий' AS last_name, 'Клієнт' AS first_name, 'Петрович' AS middle_name, '+380000000000' AS phone, register_new_client('Тестовий','Клієнт','Петрович','+380000000000') AS new_client_id;

--3
DROP FUNCTION IF EXISTS get_vehicle_history(text);

CREATE OR REPLACE FUNCTION get_vehicle_history(param_vin_code TEXT)
    RETURNS TABLE (
                      check_date TIMESTAMP,
                      odometer INT,
                      verdict VARCHAR,
                      expert_name VARCHAR
                  )
    LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
        SELECT
            Protocol.check_date,
            Protocol.odometer_reading,
            Protocol.result_verdict,
            (Employee.last_name || ' ' || Employee.first_name)::VARCHAR
        FROM Protocol
                 JOIN Vehicle ON Protocol.vehicle_id = Vehicle.vehicle_id
                 JOIN Employee ON Protocol.employee_id = Employee.employee_id
        WHERE Vehicle.vin_code = param_vin_code
        ORDER BY Protocol.check_date DESC;
END;
$$;
--
SELECT 'UA000000000000001' AS vin_code, * FROM get_vehicle_history('UA000000000000001');

--4
DROP FUNCTION IF EXISTS add_fault_to_protocol(integer, varchar);
CREATE OR REPLACE FUNCTION add_fault_to_protocol(
    param_protocol_id INT,
    param_fault_code VARCHAR
)
    RETURNS VOID
    LANGUAGE plpgsql
AS $$
DECLARE
    var_fault_id INT;
BEGIN
    SELECT fault_id INTO var_fault_id
    FROM Fault_Dictionary
    WHERE fault_code = param_fault_code;

    IF var_fault_id IS NULL THEN
        RAISE EXCEPTION 'Несправність з кодом % не знайдена', param_fault_code;
    END IF;

    INSERT INTO Protocol_Faults (protocol_id, fault_id)
    VALUES (param_protocol_id, var_fault_id);
END;
$$;
--
WITH call_result AS (SELECT add_fault_to_protocol(1, '03.1.1')) SELECT 1 AS protocol_id, '03.1.1' AS fault_code, COUNT(*) AS faults_count_after FROM Protocol_Faults WHERE protocol_id = 1;

--5
DROP FUNCTION IF EXISTS close_order(integer);
CREATE OR REPLACE FUNCTION close_order(param_order_id INT)
    RETURNS VOID
    LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE Client_Order
    SET status = 'Завершено'
    WHERE client_order_id = param_order_id;
END;
$$;
--
SELECT close_order(72);
SELECT
    client_order_id AS order_id,
    status
FROM Client_Order
WHERE client_order_id = 72;

--6
DROP FUNCTION IF EXISTS get_expert_performance(integer, integer, integer);
CREATE OR REPLACE FUNCTION get_expert_performance(
    param_employee_id INT,
    param_month INT,
    param_year INT
)
    RETURNS INT
    LANGUAGE plpgsql
AS $$
DECLARE
    var_protocol_count INT;
BEGIN
    SELECT COUNT(*) INTO var_protocol_count
    FROM Protocol
    WHERE employee_id = param_employee_id
      AND EXTRACT(MONTH FROM check_date) = param_month
      AND EXTRACT(YEAR FROM check_date) = param_year;

    RETURN var_protocol_count;
END;
$$;
--
SELECT
    17 AS employee_id,
    10 AS month,
    2025 AS year,
    get_expert_performance(17, 10, 2025) AS protocol_count;

--7
DROP FUNCTION IF EXISTS update_client_phone(integer, varchar);
CREATE OR REPLACE FUNCTION update_client_phone(
    param_client_id INT,
    param_new_phone VARCHAR
)
    RETURNS VOID
    LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE Client
    SET phone = param_new_phone
    WHERE client_id = param_client_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Клієнта з ID % не знайдено', param_client_id;
    END IF;
END;
$$;
--

SELECT update_client_phone(1, '+380501111111');
SELECT
    client_id,
    phone
FROM Client
WHERE client_id = 1;


--8
DROP FUNCTION IF EXISTS check_vin_exists(varchar);
CREATE OR REPLACE FUNCTION check_vin_exists(param_vin_code VARCHAR)
    RETURNS BOOLEAN
    LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM 1
    FROM Vehicle
    WHERE vin_code = param_vin_code;
    RETURN FOUND;
END;
$$;
--
SELECT 'UA000000000000005' AS vin_code, check_vin_exists('UA000000000000005') AS vin_exists;



--9
DROP FUNCTION IF EXISTS get_average_order_check(date, date);
CREATE OR REPLACE FUNCTION get_average_order_check(
    param_start_date DATE,
    param_end_date DATE
)
    RETURNS DECIMAL(10,2)
    LANGUAGE plpgsql
AS $$
DECLARE
    var_average_price DECIMAL(10,2);
BEGIN
    SELECT AVG(total_price) INTO var_average_price
    FROM Client_Order
    WHERE created_at BETWEEN param_start_date AND param_end_date
      AND status IN ('Оплачено', 'Завершено');
    RETURN COALESCE(var_average_price, 0);--якщо замовлень не було, то повертаємо 0
END;
$$;
--
SELECT
    '2025-01-01'::DATE AS start_date,
    '2025-12-31'::DATE AS end_date,
    get_average_order_check('2025-01-01', '2025-12-31') AS average_check;

--10
DROP FUNCTION IF EXISTS archive_unpaid_orders(integer);
CREATE OR REPLACE FUNCTION archive_unpaid_orders(param_days_old INT)
    RETURNS INT
    LANGUAGE plpgsql
AS $$
DECLARE
    var_count INT;
BEGIN
    UPDATE Client_Order
    SET status = 'Скасовано'
    WHERE status = 'Новий'
      AND created_at < NOW() - (param_days_old || ' days')::INTERVAL;
    GET DIAGNOSTICS var_count = ROW_COUNT;
    RETURN var_count;
END;
$$;
--
SELECT 30 AS days_old, archive_unpaid_orders(30) AS updated_orders_count;


--тригери

--1
CREATE OR REPLACE FUNCTION trg_update_order_price()
    RETURNS trigger
    LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE Client_Order
    SET total_price = calculate_order_total(COALESCE(new.client_order_id, old.client_order_id))
    WHERE client_order_id = COALESCE(new.client_order_id, old.client_order_id);
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS update_price_after_change ON Order_Services;
CREATE TRIGGER update_price_after_change
    AFTER INSERT OR UPDATE OR DELETE ON Order_Services
    FOR EACH ROW
EXECUTE FUNCTION trg_update_order_price();

--
INSERT INTO Order_Services (client_order_id, service_id)
VALUES (72, 1);

SELECT client_order_id, total_price
FROM Client_Order
WHERE client_order_id = 72;


--2
CREATE OR REPLACE FUNCTION trg_auto_fail_protocol()
    RETURNS trigger
    LANGUAGE plpgsql
AS $$
DECLARE
    var_criticality varchar;
BEGIN
    SELECT critical_level INTO var_criticality
    FROM Fault_Dictionary
    WHERE fault_id = new.fault_id;

    IF var_criticality IN ('Небезпечна', 'Значна') THEN
        UPDATE Protocol
        SET result_verdict = 'Негативний'
        WHERE protocol_id = new.protocol_id;
    END IF;
    RETURN new;
END;
$$;

DROP TRIGGER IF EXISTS auto_fail_on_critical_fault ON Protocol_Faults;
CREATE TRIGGER auto_fail_on_critical_fault
    AFTER INSERT ON Protocol_Faults
    FOR EACH ROW
EXECUTE FUNCTION trg_auto_fail_protocol();

--
INSERT INTO Protocol (client_order_id, vehicle_id, employee_id, post_id, odometer_reading, result_verdict)
VALUES (72, 1, 1, 1, 150000, 'Позитивний');

INSERT INTO Protocol_Faults (protocol_id, fault_id)
VALUES (
           (SELECT MAX(protocol_id) FROM Protocol),
           (SELECT fault_id FROM Fault_Dictionary WHERE critical_level = 'Небезпечна' LIMIT 1)
       );
SELECT protocol_id, result_verdict
FROM Protocol
WHERE protocol_id = (SELECT MAX(protocol_id) FROM Protocol);




--3
CREATE OR REPLACE FUNCTION trg_protect_finished_protocol()
    RETURNS trigger
    LANGUAGE plpgsql
AS $$
DECLARE
    var_order_status varchar;
BEGIN
    SELECT status INTO var_order_status
    FROM Client_Order
    WHERE client_order_id = old.client_order_id;
    IF var_order_status IN ('Завершено', 'Скасовано') THEN
        RAISE EXCEPTION 'Неможливо змінити протокол для завершеного замовлення!';
    END IF;
    RETURN old;
END;
$$;
DROP TRIGGER IF EXISTS protect_protocol_before_change ON Protocol;
CREATE TRIGGER protect_protocol_before_change
    BEFORE UPDATE OR DELETE ON Protocol
    FOR EACH ROW
EXECUTE FUNCTION trg_protect_finished_protocol();

--
UPDATE Client_Order SET status = 'Завершено' WHERE client_order_id = 1;
UPDATE Protocol
SET notes = 'Спроба зміни архіву'
WHERE client_order_id = 1;


--4
CREATE OR REPLACE FUNCTION trg_prevent_dublicate_active_orders()
    RETURNS trigger
    LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS(
        SELECT 1 FROM Client_Order
        WHERE client_id = new.client_id
          AND status = 'Новий'
          AND client_order_id IS DISTINCT FROM new.client_order_id
    ) THEN
        RAISE EXCEPTION 'У клієнта вже є активне замовлення. Спочатку завершіть його!';
    END IF;
    RETURN new;
END;
$$;

DROP TRIGGER IF EXISTS check_active_orders_before_insert ON Client_Order;
CREATE TRIGGER check_active_orders_before_insert
    BEFORE INSERT OR UPDATE ON Client_Order
    FOR EACH ROW
    WHEN (new.status = 'Новий')
EXECUTE FUNCTION trg_prevent_dublicate_active_orders();

--
INSERT INTO Client_Order (client_id, status)
SELECT client_id, 'Новий'
FROM Client_Order
WHERE client_order_id = 72;



--5
CREATE OR REPLACE FUNCTION trg_check_odometer_rollback()
    RETURNS trigger
    LANGUAGE plpgsql
AS $$
DECLARE
    var_last_odometer int;
BEGIN
    SELECT MAX(odometer_reading) INTO var_last_odometer
    FROM Protocol
    WHERE vehicle_id = new.vehicle_id
      AND check_date < new.check_date;
    IF var_last_odometer IS NOT NULL AND new.odometer_reading < var_last_odometer THEN
        RAISE WARNING 'Увага: Новий пробіг (%) менший за попередній (%)!', new.odometer_reading, var_last_odometer;
    END IF;
    RETURN new;
END;
$$;
DROP TRIGGER IF EXISTS check_odometer_before_insert ON Protocol;
CREATE TRIGGER check_odometer_before_insert
    BEFORE INSERT ON Protocol
    FOR EACH ROW
EXECUTE FUNCTION trg_check_odometer_rollback();

--
INSERT INTO Protocol (client_order_id, vehicle_id, employee_id, post_id, odometer_reading, check_date)
VALUES (
           (SELECT client_order_id FROM Client_Order LIMIT 1),
           (SELECT vehicle_id FROM Protocol ORDER BY odometer_reading DESC LIMIT 1),
           1, 1,
           100, -- ставлю малий пробіг
           NOW()
       );


--додаю "нові" замовлення
SELECT COUNT(*) AS clients_with_new
FROM (
         SELECT DISTINCT client_id
         FROM CTK.client_order
         WHERE status = 'Новий'
     ) new_orders_clients;
WITH candidate_clients AS (
    SELECT CTK.client.client_id
    FROM CTK.client
    WHERE NOT EXISTS (
        SELECT 1
        FROM CTK.client_order
        WHERE CTK.client_order.client_id = CTK.client.client_id
          AND CTK.client_order.status = 'Новий'
    )
    ORDER BY random()
    LIMIT 7
),
     inserted_new_orders AS (
         INSERT INTO CTK.client_order (created_at, total_price, status, client_id)
             SELECT
                 NOW() + (row_number() OVER ()) * INTERVAL '1 minute',
                 0.00,
                 'Новий',
                 candidate_clients.client_id
             FROM candidate_clients
             RETURNING client_order_id, created_at, total_price, status, client_id
     )
SELECT *
FROM inserted_new_orders
ORDER BY created_at DESC;

--тестове "Старе" замовлення
INSERT INTO Client_Order (client_id, created_at, status)
SELECT client_id, NOW() - INTERVAL '60 days', 'Новий'
FROM Client
LIMIT 1;


--додаю "завершені" замовлення
INSERT INTO Client_Order (created_at, total_price, status, client_id)
SELECT
    NOW() - (row_number() OVER ()) * INTERVAL '1 day',
    0.00,
    'Завершено',
    Client.client_id
FROM Client
WHERE NOT EXISTS (
    SELECT 1
    FROM Client_Order
    WHERE Client_Order.client_id = Client.client_id
      AND Client_Order.status = 'Новий'
)
LIMIT 5;

INSERT INTO Order_Services (client_order_id, service_id)
SELECT
    Client_Order.client_order_id,
    (SELECT Service.service_id FROM Service ORDER BY Service.service_id LIMIT 1)
FROM Client_Order
WHERE Client_Order.status = 'Завершено'
  AND NOT EXISTS (
    SELECT 1
    FROM Order_Services
    WHERE Order_Services.client_order_id = Client_Order.client_order_id
);
