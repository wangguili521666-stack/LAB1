-- 虚构账号。账号名已被占用时，原账号及其授权保持不变。
-- 测试环境可为名单内的种子用户启用共享演示密码。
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

SET @demo_logins_enabled = COALESCE(@demo_logins_enabled, 0);
SET @original_demo_hash = '$2a$12$owtGpa0v0TIn2lpwxNs2HuDh5kTH.cyddR2z8vMJGW17uE7JnPtBO';
SET @shared_demo_hash = '$2a$12$RpE9uwcynmLQ85ITSpcDyu1pcUKPT0AZ6Xx3RT8v8lJaIrp8yZi2q';
SET @seed_login_hash = IF(@demo_logins_enabled = 1, @shared_demo_hash, @original_demo_hash);

-- 更新旧种子需要用户名、角色及已有种子密码哈希均匹配。
UPDATE users u
JOIN seed_people p ON p.username = u.username
JOIN user_roles ur ON ur.user_id = u.id
JOIN roles r ON r.id = ur.role_id AND r.role_code = p.role_code
SET u.password_hash = @seed_login_hash,
    u.status = CASE WHEN p.role_code <> 'SYSTEM_ADMIN' THEN u.status
                    WHEN @demo_logins_enabled = 0 THEN 'DISABLED'
                    ELSE 'ACTIVE' END
WHERE (@demo_logins_enabled = 1 AND
       (BINARY u.password_hash = BINARY @original_demo_hash OR
        (p.role_code = 'SYSTEM_ADMIN' AND u.status = 'ACTIVE' AND BINARY u.password_hash = BINARY @previous_admin_hash
         AND BINARY u.password_hash <> BINARY @shared_demo_hash)))
   OR (@demo_logins_enabled = 0 AND BINARY u.password_hash = BINARY @shared_demo_hash);

DELETE p FROM seed_people p JOIN users u ON u.username = p.username;

INSERT INTO users(username, nickname, password_hash, college_id, status)
SELECT p.username, p.nickname, @seed_login_hash, c.id,
       IF(p.role_code = 'SYSTEM_ADMIN' AND @demo_logins_enabled = 0, 'DISABLED', 'ACTIVE')
FROM seed_people p LEFT JOIN colleges c ON c.name = p.college_name;

INSERT INTO user_roles(user_id, role_id)
SELECT u.id, r.id FROM seed_people p
JOIN users u ON u.username = p.username
JOIN roles r ON r.role_code = p.role_code;
DROP TEMPORARY TABLE seed_people;

-- 仅接管种子原始的禁用管理员。激活后哈希已更换，后续重放会保留改密或禁用操作。
UPDATE users u
JOIN user_roles ur ON ur.user_id = u.id
JOIN roles r ON r.id = ur.role_id
SET u.password_hash = @demo_admin_login_hash, u.status = 'ACTIVE'
WHERE u.username = 'demo_system' AND u.status = 'DISABLED'
  AND r.role_code = 'SYSTEM_ADMIN' AND BINARY u.password_hash = BINARY @original_demo_hash
  AND @demo_admin_login_hash IS NOT NULL;
