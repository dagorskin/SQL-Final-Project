-- Задание 1. Получите количество проектов, подписанных в 2023 году
SELECT COUNT(*) AS project_count
FROM stroy.project
WHERE sign_date >= DATE '2023-01-01'
  AND sign_date < DATE '2024-01-01';

-- Задание 2. Получите общий возраст сотрудников, которые были наняты в 2022 году.
SELECT TO_CHAR(SUM(AGE(birthdate)), 'FMYYYY "years" FMMM "mons" FMDD "days"') AS total_age
FROM stroy.employee
JOIN stroy.person USING (person_id)
WHERE hire_date >= DATE '2022-01-01'
  AND hire_date < DATE '2023-01-01';

-- Задание 3. Получите сотрудников, фамилия начинается на М. Всего в фамилии 8 букв и которые работают дольше других.
-- Если таких сотрудников несколько, выведите одного случайного.
SELECT
    first_name || ' ' || last_name AS employee_name,
    hire_date
FROM stroy.employee
JOIN stroy.person USING (person_id)
WHERE dismissal_date IS NULL
  AND last_name ~ '^М[[:alpha:]А-Яа-яЁё]{7}$'
ORDER BY hire_date, RANDOM()
LIMIT 1;

-- Задание 4. Получите среднее значение полных лет сотрудников, которые являются уволенными и не задействованными на проектах.
SELECT COALESCE(AVG(EXTRACT(YEAR FROM AGE(birthdate))), 0) AS average_age_years
FROM stroy.employee AS e
JOIN stroy.person USING (person_id)
WHERE e.dismissal_date IS NOT NULL
  AND NOT EXISTS (
      SELECT 1
      FROM stroy.project AS pr
      WHERE pr.project_manager_id = e.employee_id
         OR e.employee_id = ANY(pr.employees_id)
  );

-- Задание 5. Чему равна сумма полученных платежей от контрагентов из Жуковский, Россия.
SELECT SUM(amount) AS total_received
FROM stroy.project_payment
JOIN stroy.project USING (project_id)
JOIN stroy.customer USING (customer_id)
JOIN stroy.address USING (address_id)
JOIN stroy.city USING (city_id)
JOIN stroy.country USING (country_id)
WHERE city_name = 'Жуковский'
  AND country_name = 'Россия'
  AND fact_transaction_timestamp IS NOT NULL;

-- Задание 6. Пусть руководитель проекта получает премию в 1% от стоимости завершенного проекта.
-- Если взять все завершенные проекты, какой руководитель проекта получит самый большой бонус?
SELECT
    pr.project_manager_id,
    p.full_fio,
    SUM(pr.project_cost) * 0.01 AS total_bonus
FROM stroy.project AS pr
JOIN stroy.employee AS e ON e.employee_id = pr.project_manager_id
JOIN stroy.person AS p USING (person_id)
WHERE pr.status = 'Завершен'
GROUP BY pr.project_manager_id, p.full_fio
ORDER BY total_bonus DESC
FETCH FIRST 1 ROW WITH TIES;

-- Задание 7. Получите накопительный итог планируемых авансовых платежей на каждый месяц в отдельности.
WITH running_advances AS (
    SELECT
        plan_payment_date,
        SUM(amount) OVER (
            PARTITION BY DATE_TRUNC('month', plan_payment_date)
            ORDER BY plan_payment_date
        ) AS running_total
    FROM stroy.project_payment
    WHERE payment_type = 'Авансовый'
)
SELECT MIN(plan_payment_date) AS first_exceedance_date
FROM running_advances
WHERE running_total > 30000000
GROUP BY DATE_TRUNC('month', plan_payment_date)
ORDER BY first_exceedance_date;

-- Задание 8. Используя рекурсию, посчитайте сумму фактических окладов сотрудников
-- из структурного подразделения с id равным 17 и всех дочерних подразделений.
WITH RECURSIVE department_units AS (
    SELECT unit_id
    FROM stroy.company_structure
    WHERE unit_id = 17

    UNION

    SELECT child.unit_id
    FROM stroy.company_structure AS child
    JOIN department_units AS parent ON parent.unit_id = child.parent_id
)
SELECT SUM(salary * rate) AS total_salary
FROM department_units
JOIN stroy."position" USING (unit_id)
JOIN stroy.employee_position USING (position_id);

-- Задание 9. Годы, в которых стоимость проектов меньше суммы скользящих средних платежей
WITH numbered_payments AS (
    SELECT
        EXTRACT(YEAR FROM fact_transaction_timestamp) AS payment_year,
        amount,
        ROW_NUMBER() OVER (
            PARTITION BY EXTRACT(YEAR FROM fact_transaction_timestamp)
            ORDER BY fact_transaction_timestamp, project_payment_id
        ) AS payment_number
    FROM stroy.project_payment
    WHERE fact_transaction_timestamp IS NOT NULL
),
payment_averages AS (
    SELECT AVG(amount) OVER (
        PARTITION BY payment_year
        ORDER BY payment_number
        ROWS BETWEEN 2 PRECEDING AND 2 FOLLOWING
    ) AS moving_average
    FROM numbered_payments
    WHERE payment_number % 5 = 0
)
SELECT
    EXTRACT(YEAR FROM sign_date) AS project_year,
    SUM(project_cost) AS total_project_cost
FROM stroy.project
GROUP BY project_year
HAVING SUM(project_cost) < (SELECT SUM(moving_average) FROM payment_averages)
ORDER BY project_year;

-- Задание 10. Материализованный отчёт по проектам и их последним фактическим оплатам
CREATE MATERIALIZED VIEW IF NOT EXISTS stroy.project_payment_report AS
WITH last_payments AS (
    SELECT DISTINCT ON (project_id)
        project_id,
        fact_transaction_timestamp::date AS last_payment_date,
        amount AS last_payment_amount
    FROM stroy.project_payment
    WHERE fact_transaction_timestamp IS NOT NULL
    ORDER BY project_id, fact_transaction_timestamp DESC, project_payment_id DESC
),
customer_work_types AS (
    SELECT
        customer_id,
        STRING_AGG(DISTINCT type_of_work_name, ', ' ORDER BY type_of_work_name) AS work_types
    FROM stroy.customer_type_of_work
    JOIN stroy.type_of_work USING (type_of_work_id)
    GROUP BY customer_id
)
SELECT
    pr.project_id,
    pr.project_name,
    lp.last_payment_date,
    lp.last_payment_amount,
    p.full_fio AS manager_full_name,
    c.customer_name,
    wt.work_types
FROM stroy.project AS pr
JOIN stroy.employee AS e ON e.employee_id = pr.project_manager_id
JOIN stroy.person AS p USING (person_id)
JOIN stroy.customer AS c USING (customer_id)
LEFT JOIN last_payments AS lp USING (project_id)
LEFT JOIN customer_work_types AS wt USING (customer_id)
WITH NO DATA;

REFRESH MATERIALIZED VIEW stroy.project_payment_report;
