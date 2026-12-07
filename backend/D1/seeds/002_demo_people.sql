-- 虚构账号。账号名已被占用时，原账号及其授权保持不变。
-- 系统管理员样例为禁用状态，避免计入最后一名启用管理员保护。
INSERT IGNORE INTO colleges(name) VALUES
  ('计算机学院'),
  ('数学学院'),
  ('物理学院'),
  ('外国语学院'),
  ('设计学院'),
  ('工程学院');

CREATE TEMPORARY TABLE seed_people (
  username VARCHAR(50) PRIMARY KEY, nickname VARCHAR(50) NOT NULL,
  college_name VARCHAR(100), role_code VARCHAR(50) NOT NULL
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO seed_people VALUES
  ('demo_stu_01', '许沐', '计算机学院', 'STUDENT'),
  ('demo_stu_02', '沈星', '数学学院', 'STUDENT'),
  ('demo_stu_03', '林溪', '物理学院', 'STUDENT'),
  ('demo_stu_04', '方舟', '外国语学院', 'STUDENT'),
  ('demo_stu_05', '程墨', '设计学院', 'STUDENT'),
  ('demo_stu_06', '叶青', '工程学院', 'STUDENT'),
  ('demo_stu_07', '白露', '计算机学院', 'STUDENT'),
  ('demo_stu_08', '江帆', '数学学院', 'STUDENT'),
  ('demo_stu_09', '顾遥', '物理学院', 'STUDENT'),
  ('demo_stu_10', '苏禾', '外国语学院', 'STUDENT'),
  ('demo_stu_11', '罗宁', '设计学院', 'STUDENT'),
  ('demo_stu_12', '夏栀', '工程学院', 'STUDENT'),
  ('demo_stu_13', '季川', '计算机学院', 'STUDENT'),
  ('demo_stu_14', '向晚', '数学学院', 'STUDENT'),
  ('demo_stu_15', '齐悦', '物理学院', 'STUDENT'),
  ('demo_stu_16', '许澄', '外国语学院', 'STUDENT'),
  ('demo_stu_17', '何弦', '设计学院', 'STUDENT'),
  ('demo_stu_18', '唐棠', '工程学院', 'STUDENT'),
  ('demo_teacher_cs', '周衡', '计算机学院', 'TEACHER'),
  ('demo_teacher_art', '陈绘', '设计学院', 'TEACHER'),
  ('demo_room_math', '孟然', '数学学院', 'CLASSROOM_ADMIN'),
  ('demo_room_eng', '陆桥', '工程学院', 'CLASSROOM_ADMIN'),
  ('demo_operations', '高晴', NULL, 'OPERATION_ADMIN'),
  ('demo_property', '梁宇', NULL, 'PROPERTY_ADMIN'),
  ('demo_repair_a', '吴桐', NULL, 'REPAIR_WORKER'),
  ('demo_repair_b', '郑安', NULL, 'REPAIR_WORKER'),
  ('demo_system', '黎明', NULL, 'SYSTEM_ADMIN');

DELETE p FROM seed_people p JOIN users u ON u.username = p.username;

INSERT INTO users(username, nickname, password_hash, college_id, status)
SELECT p.username, p.nickname, '$2a$12$owtGpa0v0TIn2lpwxNs2HuDh5kTH.cyddR2z8vMJGW17uE7JnPtBO', c.id,
       IF(p.role_code = 'SYSTEM_ADMIN', 'DISABLED', 'ACTIVE')
FROM seed_people p LEFT JOIN colleges c ON c.name = p.college_name;

INSERT INTO user_roles(user_id, role_id)
SELECT u.id, r.id FROM seed_people p
JOIN users u ON u.username = p.username
JOIN roles r ON r.role_code = p.role_code;
DROP TEMPORARY TABLE seed_people;
