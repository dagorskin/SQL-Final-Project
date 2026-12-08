-- Задание 1. Количество проектов, подписанных в 2023 году
SELECT COUNT(*) AS project_count
FROM stroy.project
WHERE sign_date >= DATE '2023-01-01'
  AND sign_date < DATE '2024-01-01';

-- Задание 2. Суммарный возраст сотрудников, нанятых в 2022 году, на дату запроса
SELECT JUSTIFY_DAYS(SUM(AGE(p.birthdate))) AS total_age
FROM stroy.employee AS e
JOIN stroy.person AS p ON p.person_id = e.person_id
WHERE e.hire_date >= DATE '2022-01-01'
  AND e.hire_date < DATE '2023-01-01';

-- Задание 3. Сотрудник с наибольшим стажем среди тех, у кого фамилия из 8 букв на «М»
SELECT
    p.first_name || ' ' || p.last_name AS employee_name,
    e.hire_date
FROM stroy.employee AS e
JOIN stroy.person AS p ON p.person_id = e.person_id
WHERE e.dismissal_date IS NULL
  AND p.last_name LIKE 'М%'
  AND CHAR_LENGTH(p.last_name) = 8
ORDER BY e.hire_date, RANDOM()
LIMIT 1;

-- Задание 4. Средний возраст уволенных сотрудников, не участвующих в проектах
SELECT COALESCE(AVG(EXTRACT(YEAR FROM AGE(p.birthdate))), 0) AS average_age_years
FROM stroy.employee AS e
JOIN stroy.person AS p ON p.person_id = e.person_id
WHERE e.dismissal_date IS NOT NULL
  AND NOT EXISTS (
      SELECT 1
      FROM stroy.project AS pr
      WHERE pr.project_manager_id = e.employee_id
         OR e.employee_id = ANY(pr.employees_id)
  );

-- Задание 5. Сумма полученных платежей от контрагентов из Жуковского (Россия)
SELECT SUM(pp.amount) AS total_received
FROM stroy.project_payment AS pp
JOIN stroy.project AS pr ON pr.project_id = pp.project_id
JOIN stroy.customer AS c ON c.customer_id = pr.customer_id
JOIN stroy.address AS a ON a.address_id = c.address_id
JOIN stroy.city AS city ON city.city_id = a.city_id
JOIN stroy.country AS country ON country.country_id = city.country_id
WHERE city.city_name = 'Жуковский'
  AND country.country_name = 'Россия'
  AND pp.fact_transaction_timestamp IS NOT NULL;
