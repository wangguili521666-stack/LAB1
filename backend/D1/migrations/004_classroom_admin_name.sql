START TRANSACTION;

UPDATE roles SET role_name = '教室管理员'
WHERE role_code = 'CLASSROOM_ADMIN' AND role_name = '自习室管理员';

-- 仅清理未分配、未配置权限的默认误设角色。
DELETE FROM roles
WHERE role_code = 'TEACHER_ADMIN' AND role_name = '教师管理员'
  AND description = '教师管理'
  AND NOT EXISTS (SELECT 1 FROM user_roles WHERE role_id = roles.id)
  AND NOT EXISTS (SELECT 1 FROM role_permissions WHERE id_role = roles.id);

UPDATE roles SET role_name = '历史角色（原教师管理员）'
WHERE role_code = 'TEACHER_ADMIN' AND role_name = '教师管理员';

COMMIT;
