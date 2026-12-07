-- Задание 1. Количество проектов, подписанных в 2023 году.
SELECT COUNT(*) AS project_count
FROM stroy.project
WHERE sign_date >= DATE '2023-01-01'
  AND sign_date < DATE '2024-01-01';
