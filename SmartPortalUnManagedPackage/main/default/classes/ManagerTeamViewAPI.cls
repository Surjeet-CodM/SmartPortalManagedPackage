/**
 * @description REST API endpoint for Manager Team View
 * @createdDate - 10/09/2026
 * @createdBy - Abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */

@RestResource(urlMapping = '/ManagerTeamViewAPI/*')
global with sharing class ManagerTeamViewAPI {
    
    class responseData {
        String successMessage;
        Integer totalTeamMembers;
        List<teamMemberData> teamMembers = new List<teamMemberData>();
    }
    
    class requestData {
        String employeeId;
    }
    
    class teamMemberData {
        String employeeStatus;
        String employeeName;
        String employeeId;
        String designation;
        String role;
        String projectName;
    }
    
    @HttpPost
    global static void getManagerTeam() {
        Integer statusCode = 200;
        Integer errorCode = 400;
        
        try {
            requestData req = (requestData)JSON.deserialize(RestContext.request.requestBody.toString(), requestData.class);
            responseData res = new responseData();
            Set<String> employeeIdsSet = new Set<String>();
            
            if(!String.isBlank(req.employeeId)) {
                List<Contact> managerList = [SELECT Id, Name, Work_Department__c, Role_Formula__c 
                FROM Contact WHERE Id = :req.employeeId LIMIT 1];
                
                if(!managerList.isEmpty()) {
                    Contact manager = managerList[0];
                    
                    if(manager.Work_Department__c == 'Management' && manager.Role_Formula__c == 'Manager') {
                        // if(manager.Role_Formula__c == 'CEO' || manager.Role_Formula__c == 'Manager'|| manager.Role_Formula__c == 'HR') {
                            
                            List<ProjectAssignment__c> assignments = [SELECT Id, Project__r.Name, Assignment_Manager__c,Assignment_Manager__r.Name , Employee__c, Employee__r.Name, Employee__r.Designation__c,Employee__r.Role_Formula__c FROM ProjectAssignment__c WHERE Assignment_Manager__c = :manager.Id ORDER BY Employee__r.Designation__c ASC NULLS LAST];
                            for(ProjectAssignment__c assignment : assignments) {
                                if(assignment.Employee__c != null) {
                                    teamMemberData teamMember = new teamMemberData();
                                    teamMember.employeeId = String.valueOf(assignment.Employee__c);
                                    teamMember.employeeName =  assignment.Employee__r.Name ;
                                    teamMember.designation =  assignment.Employee__r.Designation__c ;
                                    teamMember.role =  assignment.Employee__r.Role_Formula__c ;
                                    teamMember.projectName = assignment.Project__r.Name;
                                    res.teamMembers.add(teamMember);
                                    employeeIdsSet.add(teamMember.employeeId) ;
                                }
                            }
                            
                            Map<String,String> empStatusMap= getEmployeeAttendanceStatus(employeeIdsSet);
                            
                            for (teamMemberData eachMember : res.teamMembers) {
                                if (empStatusMap.containsKey(eachMember.employeeId)) {
                                    eachMember.employeeStatus = empStatusMap.get(eachMember.employeeId);
                                }
                            }
                            
                            
                            res.totalTeamMembers = employeeIdsSet.size();
                            
                            if(!res.teamMembers.isEmpty()) {
                                res.successMessage = 'Manager team retrieved successfully.';
                            } else {
                                res.successMessage = 'No team members found for the specified manager.';
                            }
                            
                            generateResponse(res, statusCode);
                            return;
                            
                        }else {
                            generateResponse('The specified contact does not belong to Management.', errorCode);
                            return;
                        }
                        
                    } else {
                        generateResponse('Manager not found.', errorCode);
                        return;
                    }
                    
                } else {
                    generateResponse('Manager record ID is required.', errorCode);
                    return;
                }
                
            } catch(Exception e) {
                generateResponse(e.getMessage() + '___' + e.getStackTraceString(), errorCode);
            }
        }
        
        public static void generateResponse(Object messageObj, Integer statusCode) {
            RestContext.response.statusCode = statusCode;
            RestContext.response.responseBody = Blob.valueOf(JSON.serialize(messageObj));
        }
        
        private static Map<String, String> getEmployeeAttendanceStatus(Set<String> employeeIdsSet) {
            Map<String, String> employeeStatusMap = new Map<String, String>();
            Set<String> attendanceEmployeeIds = new Set<String>();
            
            Date todayDate = Date.today();
            
            if(employeeIdsSet != null && !employeeIdsSet.isEmpty()) {
                
                List<Attendance_Log__c> attendanceLogs = [SELECT Id, Employee__c FROM Attendance_Log__c WHERE Employee__c IN :employeeIdsSet AND CreatedDate = TODAY];
                
                for(Attendance_Log__c attendanceLog : attendanceLogs) {
                    if(attendanceLog.Employee__c != null) {
                        employeeStatusMap.put(String.valueOf(attendanceLog.Employee__c), 'Present');
                        attendanceEmployeeIds.add(String.valueOf(attendanceLog.Employee__c));
                    }
                }
                
                Set<String> remainingEmployeeIds = new Set<String>();
                remainingEmployeeIds.addAll(employeeIdsSet);
                remainingEmployeeIds.removeAll(attendanceEmployeeIds);
                
                if(!remainingEmployeeIds.isEmpty()) {
                    List<Leave_Request__c> leaveRequests = [SELECT Id, Employee__c FROM Leave_Request__c WHERE Employee__c IN :remainingEmployeeIds AND Status__c = 'Approved' AND Start_Date__c <= TODAY  AND End_Date__c >= TODAY];
                    
                    Set<String> leaveEmployeeIds = new Set<String>();
                    
                    for(Leave_Request__c leaveRequest : leaveRequests) {
                        if(leaveRequest.Employee__c != null) {
                            employeeStatusMap.put(String.valueOf(leaveRequest.Employee__c), 'On Leave');
                            leaveEmployeeIds.add(String.valueOf(leaveRequest.Employee__c));
                        }
                    }
                    
                    remainingEmployeeIds.removeAll(leaveEmployeeIds);
                    
                    for(String employeeId : remainingEmployeeIds) {
                        employeeStatusMap.put(employeeId, 'Absent');
                    }
                }
            }
            
            return employeeStatusMap;
        }
    }