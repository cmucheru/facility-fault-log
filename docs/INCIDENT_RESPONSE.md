# Incident response procedures

## Severity levels
I have defined two severity levels: 
1. CRITICAL 
2. HIGH <br>

CRITICAL severity requires immediate response within minutes.<br>
It means the app is down and the core features such as reporting faults cannot be done. <br>

HIGH severity requires urgent response but not necessarily within minutes. <br>
This severity indicates the system is degraded such as 
a slow application to users caused by high memory above healthy percentage but application is still working. <br>


## Who is told, how, and how fast
- In this project, there is one email recipient. 
- Multiple recipients could be added for redundancy.
- In case of an alert, email is sent to the specified person.
- Users are informed by the developer about the incident.

## First five minutes
- Check if server is up on the cloud's dashboard.
- First I check Prometheus, Grafana and AlertManager. 
- Then, I ssh to check the exact failing issues of the selected 5 to monitor. 


| Alert | Fires when | For | Severity | First action |
| :--- | :--- | :--- | :--- | :--- |
| ServiceUnreachable | The readiness probe through Nginx fails | 1 min | CRITICAL | Check the server in the AWS console, then SSH |
| DatabaseUnreachable | The app cannot query PostgreSQL (app_database_up is 0) | 5 min | CRITICAL | Check the database container |
| HighServerErrorRate | More than 5 percent of requests return 5xx, health and metrics paths excluded | 5 min | CRITICAL | Read the app logs |
| HighMemoryUsage | Memory use above 90 percent | 2 min | HIGH | free -h, docker stats |
| DiskFillingUp | Root disk above 85 percent | 5 min | HIGH | df -h, docker system df |


## Runbook per alert 
1. Service Unreachable (CRITICAL)
- Meaning for users: users cannot view the fault log, or report incidents.
- Fires when: readiness probe through Nginx probe fails 1 min
- Firing time: 1 minute
- Check: server is up via cloud dashboard, Nginx is up via ```curl -I http://localhost:80```, service (faultlog-app-1) is up via ```sudo docker ps``` in the server.
- Cause: database deliberately stopped ( in this drill), service bugs etc
- Fix: restart the service, fix Nginx or/and server depending on what's broken.
- Confirm Recovery: check service container is up via, ```sudo docker ps```, check ```/healthz``` and ```/app``` which has the fault list.
- If the fix fails: read the service logs, rollback to a previous container image if there exists one.


2. Database unreachable (CRITICAL)
- Meaning for users:  users cannot view the fault log, or report incidents.
- Fires when: app cannot query PostgreSQL 
- Firing time: 5 minutes
- Check: database (faultlog-db-1) is up via ```sudo docker ps``` in the server.
- Cause: database deliberately stopped( per this drill), memory exceeded.
- Fix: start the database via ```sudo docker start faultlog-db-1``` in the server.
- Confirm recovery: the /readyz page shows status is ready for the database and the alerts are inactive.
- If the fix fails: Wait for a few minutes, then check if database container started. If it fails to get fix, ensure the volume data is backed-up, you must never delete the volume.

3. High memory usage (HIGH)
- Meaning for users: site is slow for users
- Fires when: Memory use above 90 percent
- Firing time: 2 minutes
- Check: memory usage of the service via the server; ```sudo docker stats --no-stream```
- Cause: memory leaks in the service, running many containers in a constrained memory
- Fix: cap the memory limit in the container, check the service code
- Confirm recovery: check memory usage of the service against the desired via ```sudo docker stats --no-stream```
- If the fix fails: rollback to a previous container image, fix the service code and deploy a new release
- **This was not yet tested in the drill*

4. Disk filling up (HIGH)
- Meaning for users: site slow to users or at risk of becoming unavailable
- Fires when: Root disk above 85 percent
- Firing time: 5 minutes
- Check: disk capacity in server via ```df -h``` and accumulated images by size via ```sudo docker system df```
- Cause: accumulated images, unchecked image sizes
- Fix: prune old images. ```sudo docker image prune -a```
- Confirm recovery: check disk capacity in server via ```df -h```
- If the fix fails: find a possibility of adding more disk
- **This was not yet tested in the drill*

5. High server error rate (CRITICAL)
- Meaning for users: users cannot access the facility fault log or report incidents
 - Fires when: More than 5 percent of requests return `5xx` errors, health and metrics path excluded
-  Firing time: 5 minutes
-  Check: Alertmanager for active high server rate, check service logs
-  Cause: database unreachable, disk filling up, release with bugs
-  Fix: check database is up in server via ```sudo docker ps```, check disk capacity in server via ```df -h```
-  Confirm recovery: check service container is up via, ```sudo docker ps```, check ```/healthz``` and ```/app``` which has the fault list.
-  If the fix fails: read the service logs, rollback to a previous container image if there exists one.
-  **This error occur ONLY occurs if a user visits the site when it is unreachable.*


## Rollback
- When: after a release that turns "green" but misbehaves later and restarting does not resolve the issue>
- Steps: find the running one ```sudo cat /opt/app/current```, list saved ones ```sudo ls -1t /opt/app/releases```, pick the one before the bad one and redeploy it
       ```sudo bash /opt/app/releases/<id>/deploy.sh <id>```
- Confirm: the service is up and the id is right via ```curl http://localhost:8000/healthz```
- Final: git revert the bad commit and push to ensure the pipeline does not run the bad code.
- Manual rollback tested as per ![rollback](evidence/t7-rollback.png)

## Post-incident review
- Impact - The app was down so users could not report faults to the app for 15 minutes(first drill), 4 minutes (second drill) and 11 minutes ( third drill)
- Timeline - The timeline is per the drill below.
- Detection -
    -  ServiceUnreachable, DatabaseUnreachable, HighServerErrorRate fired for drill 1
    -  ServiceUnreachable and HighServerErrorRate for drill 2 
    -  ServiceUnreachable, DatabaseUnreachable for drill 3
- Root cause - I stopped the database container deliberately as a drill for this exercise.
- Resolution - The database was started.
- Lessons - Alerts needs notification channel, some alerts e.g HighServerErrorRate fired only with users visiting the fault log page ```/app```. The 5 minutes delay for database is intentional, so the drill 2 did not have DatabaseUnreachable alert since it resolved in 4 minutes.
- Actions -  More drills, backup, second recipient and working links in the emails.

## Drills timeline
### First drill: 5th December, 2026
- I took the database down at 12:51:00 EAT 
- The app became unreachable at 12:52:20 EAT
- The database became unreachable at 12:56:35 EAT.
- HighServerErrorRate activated at 12:57:05  EAT. 
- The database was started at 13:04:17 EAT.
- Service restored at 13:05:56 EAT.
- Alerts fired: ServiceUnreachable, DatabaseUnreachable, HighServerErrorRate

### Second drill: 5th December, 2026 
- I took the database down at 15:12:15 EAT.
- The database was started at 15:15:54. EAT
- Service restored at 15:16:24 EAT.
- Alerts fired: ServiceUnreachable, HighServerErrorRate


### For the first and second drills, users:
- Saw the landing page ```/```
- Could not see the facility fault log page ```/app```
- The database indicated unavailable at ```/readyz```
- The site was ok at ```/healthz```

### Third drill: ( about 11 minutes) 6th December, 2026 
- Database was stopped at 11:34:30 EAT
- ServiceUnreachable email alert at 11:36 EAT
- DatabaseUnreachable email alert at 11:40 EAT
- Database started was 11:45:19 EAT
- ServiceUnreachable resolved	email alert at 11:46 EAT
- DatabaseUnreachable resolved email alert at 11:50 EAT
- Alerts fired: ServiceUnreachable, DatabaseUnreachable
  
In incident response, time per incident is important and is determined by kind of incident that occured. In this project, all errors are cleared within 5 minutes after fixing the database issue. 
