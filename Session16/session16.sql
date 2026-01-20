create database quanlybanhang;
use quanlybanhang;

-- bảng khách hàng
create table customers (
    customer_id int auto_increment primary key,
    customer_name varchar(100) not null,
    phone varchar(20) not null unique,
    address varchar(255)
);

-- bảng sản phẩm
create table products (
    product_id int auto_increment primary key,
    product_name varchar(100) not null unique,
    price decimal(10,2) not null,
    quantity int not null check (quantity >= 0),
    category varchar(50) not null
);

-- bảng nhân viên
create table employees (
    employee_id int auto_increment primary key,
    employee_name varchar(100) not null,
    birthday date,
    position varchar(50) not null,
    salary decimal(10,2) not null,
    revenue decimal(10,2) default 0
);

-- bảng đơn hàng
create table orders (
    order_id int auto_increment primary key,
    customer_id int,
    employee_id int,
    order_date datetime default current_timestamp,
    total_amount decimal(10,2) default 0,
    foreign key (customer_id) references customers(customer_id),
    foreign key (employee_id) references employees(employee_id)
);

-- bảng chi tiết đơn hàng
create table orderdetails (
    order_detail_id int auto_increment primary key,
    order_id int,
    product_id int,
    quantity int not null check (quantity > 0),
    unit_price decimal(10,2) not null,
    foreign key (order_id) references orders(order_id),
    foreign key (product_id) references products(product_id)
);

-- 3.1 thêm email cho customers
alter table customers
add email varchar(100) not null unique;

-- 3.2 xóa ngày sinh khỏi employees
alter table employees
drop birthday;

insert into customers (customer_name, phone, address, email) values
('Nguyễn Văn A','0901111111','Hà Nội','a@gmail.com'),
('Trần Thị B','0902222222','HCM','b@gmail.com'),
('Lê Văn C','0903333333','Đà Nẵng','c@gmail.com'),
('Phạm Thị D','0904444444','Huế','d@gmail.com'),
('Hoàng Văn E','0905555555','Cần Thơ','e@gmail.com');

insert into products (product_name, price, quantity, category) values
('Laptop HP',1000,200,'Laptop'),
('Chuột Logitech',20,500,'Phụ kiện'),
('Bàn phím',30,300,'Phụ kiện'),
('Màn hình Dell',200,150,'Màn hình'),
('Tai nghe Sony',80,400,'Âm thanh');

insert into employees (employee_name, position, salary) values
('Nguyễn Sales 1','Sales',800),
('Nguyễn Sales 2','Sales',850),
('Trưởng phòng','Manager',1500),
('Kế toán','Accountant',900),
('Kho','Warehouse',700);

insert into orders (customer_id, employee_id) values
(1,1),(2,2),(3,1),(1,2),(4,1);

insert into orderdetails (order_id, product_id, quantity, unit_price) values
(1,1,2,1000),
(1,2,5,20),
(2,3,10,30),
(3,1,1,1000),
(4,4,3,200);

select customer_id, customer_name, email, phone, address
from customers;

update products
set product_name = 'Laptop Dell XPS',
    price = 99.99
where product_id = 1;

select o.order_id,
       c.customer_name,
       e.employee_name,
       o.total_amount,
       o.order_date
from orders o
join customers c on o.customer_id = c.customer_id
join employees e on o.employee_id = e.employee_id;

select c.customer_id, c.customer_name, count(o.order_id) as total_orders
from customers c
left join orders o on c.customer_id = o.customer_id
group by c.customer_id, c.customer_name;

select e.employee_id, e.employee_name,
       sum(o.total_amount) as revenue
from employees e
join orders o on e.employee_id = o.employee_id
where year(o.order_date) = year(curdate())
group by e.employee_id, e.employee_name;

select p.product_id, p.product_name,
       sum(od.quantity) as total_quantity
from orderdetails od
join products p on od.product_id = p.product_id
join orders o on od.order_id = o.order_id
where month(o.order_date) = month(curdate())
  and year(o.order_date) = year(curdate())
group by p.product_id, p.product_name
having total_quantity > 100
order by total_quantity desc;

select c.customer_id, c.customer_name
from customers c
left join orders o on c.customer_id = o.customer_id
where o.order_id is null;

select *
from products
where price > (select avg(price) from products);

select c.customer_id, c.customer_name,
       sum(o.total_amount) as total_spent
from customers c
join orders o on c.customer_id = o.customer_id
group by c.customer_id, c.customer_name
having total_spent = (
    select max(total)
    from (
        select sum(total_amount) as total
        from orders
        group by customer_id
    ) t
);

create view view_order_list as
select o.order_id, c.customer_name, e.employee_name,
       o.total_amount, o.order_date
from orders o
join customers c on o.customer_id = c.customer_id
join employees e on o.employee_id = e.employee_id
order by o.order_date desc;

create view view_order_detail_product as
select od.order_detail_id, p.product_name,
       od.quantity, od.unit_price
from orderdetails od
join products p on od.product_id = p.product_id
order by od.quantity desc;

delimiter //

create procedure proc_insert_employee(
    in p_name varchar(100),
    in p_position varchar(50),
    in p_salary decimal(10,2),
    out p_id int
)
begin
    insert into employees(employee_name, position, salary)
    values (p_name, p_position, p_salary);

    set p_id = last_insert_id();
end//

delimiter ;

delimiter //

create trigger trigger_after_insert_order_details
before insert on orderdetails
for each row
begin
    declare stock int;

    select quantity into stock
    from products
    where product_id = new.product_id;

    if stock < new.quantity then
        signal sqlstate '45000'
        set message_text = 'Số lượng sản phẩm trong kho không đủ';
    else
        update products
        set quantity = quantity - new.quantity
        where product_id = new.product_id;
    end if;
end//

delimiter ;

delimiter //

create procedure proc_insert_order_details(
    in p_order_id int,
    in p_product_id int,
    in p_quantity int,
    in p_price decimal(10,2)
)
begin
    declare exit handler for sqlexception
    begin
        rollback;
    end;

    start transaction;

    if not exists (select 1 from orders where order_id = p_order_id) then
        signal sqlstate '45000'
        set message_text = 'không tồn tại mã hóa đơn';
    end if;

    insert into orderdetails(order_id, product_id, quantity, unit_price)
    values (p_order_id, p_product_id, p_quantity, p_price);

    update orders
    set total_amount = total_amount + (p_quantity * p_price)
    where order_id = p_order_id;

    commit;
end//

delimiter ;
