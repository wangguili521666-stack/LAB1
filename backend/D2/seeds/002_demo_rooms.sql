-- 公共教室，适配各环境独立生成的学院 ID。标记用于识别本批次资源。
-- 只为本次新建的教室生成座位，不会补回后来删除或改名的座位。
CREATE TEMPORARY TABLE seed_rooms (
  n INT PRIMARY KEY, building VARCHAR(100), room_number VARCHAR(30),
  purpose VARCHAR(20), opens TIME, closes TIME, whole BOOLEAN,
  projector BOOLEAN, status VARCHAR(20)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
INSERT INTO seed_rooms VALUES
  (1, '明理楼', '101', '研讨', '08:00', '22:00', 1, 1, 'AVAILABLE'),
  (2, '明理楼', '203', '自习', '07:00', '23:00', 0, 0, 'AVAILABLE'),
  (3, '格致楼', 'A102', '实验', '09:00', '18:00', 1, 1, 'AVAILABLE'),
  (4, '格致楼', 'B305', '研讨', '08:30', '20:30', 1, 1, 'AVAILABLE'),
  (5, '文澜楼', '201', '语言', '08:00', '21:30', 1, 1, 'AVAILABLE'),
  (6, '文澜楼', '402', '阅览', '07:30', '22:00', 0, 0, 'AVAILABLE'),
  (7, '创意工坊', 'S01', '设计', '09:00', '21:00', 1, 1, 'AVAILABLE'),
  (8, '工程中心', 'E12', '实训', '08:30', '18:30', 1, 1, 'MAINTENANCE'),
  (9, '图书馆', '东301', '自习', '07:00', '23:00', 0, 0, 'AVAILABLE'),
  (10, '图书馆', '西302', '阅览', '08:00', '22:00', 0, 0, 'AVAILABLE');

DELETE s FROM seed_rooms s JOIN classrooms c
  ON JSON_UNQUOTE(JSON_EXTRACT(c.equipment,'$.demo_key')) = CONCAT('lab1-campus-v1-',s.n)
  OR (c.building=s.building AND c.room_number=s.room_number);

INSERT INTO classrooms(building,room_number,college_id,capacity,equipment,status,is_bookable_whole,open_time,close_time)
SELECT building, room_number, NULL, 10,
       JSON_OBJECT('demo_key',CONCAT('lab1-campus-v1-',n),'purpose',purpose,
                   'projector',IF(projector,CAST('true' AS JSON),CAST('false' AS JSON))),
       status,whole,opens,closes FROM seed_rooms;

INSERT INTO seats(classroom_id,seat_number,socket_type,status)
WITH RECURSIVE positions(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM positions WHERE n<10)
SELECT c.id, CONCAT(IF(p.n<=5,'A','B'),LPAD(MOD(p.n-1,5)+1,2,'0')),
       ELT(MOD(s.n+p.n,3)+1,'NONE','FIXED','RAIL'),
       CASE WHEN p.n=10 AND s.n IN (3,7) THEN 'MAINTENANCE'
            WHEN p.n=9 AND s.n=5 THEN 'DISABLED' ELSE 'AVAILABLE' END
FROM seed_rooms s JOIN classrooms c
  ON JSON_UNQUOTE(JSON_EXTRACT(c.equipment,'$.demo_key')) = CONCAT('lab1-campus-v1-',s.n)
CROSS JOIN positions p;
DROP TEMPORARY TABLE seed_rooms;
