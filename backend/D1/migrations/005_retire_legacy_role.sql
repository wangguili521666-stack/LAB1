-- Preserve existing bindings and permission sets when upgrading older deployments.
START TRANSACTION;
UPDATE roles SET role_name = '教室管理员' WHERE role_code = 'CLASSROOM_ADMIN';
UPDATE roles SET role_name = '历史授权（仅可撤销）', description = '仅保留升级前的用户授权'
WHERE role_code = 'TEACHER_ADMIN';
COMMIT;
