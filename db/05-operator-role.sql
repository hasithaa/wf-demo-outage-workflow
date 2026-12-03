-- The control-room operator: the restoreLine approval is addressed to the role Operator, and the console forwards its
-- role names to the Workflow Management API. For the demo the role goes to the Super Admins group (admin / admin).
USE icp_db;

INSERT IGNORE INTO roles_v2 (role_id, role_name, org_id, description) VALUES
    ('d1000000-0000-4000-8000-000000000001', 'Operator', 1, 'Control-room operator: approves switching');

INSERT IGNORE INTO group_role_mapping (group_id, role_id, org_uuid)
SELECT group_id, 'd1000000-0000-4000-8000-000000000001', 1 FROM user_groups WHERE group_name = 'Super Admins';

INSERT IGNORE INTO role_permission_mapping (role_id, permission_id)
SELECT 'd1000000-0000-4000-8000-000000000001', permission_id FROM permissions
 WHERE permission_name IN ('workflow_mgt:view_workflows', 'workflow_mgt:manage_workflows',
                           'workflow_mgt:view_human_tasks', 'workflow_mgt:manage_human_tasks',
                           'project_mgt:view', 'integration_mgt:view', 'observability_mgt:view_logs');
