/**
 * @description REST API endpoint for Organization Directory
 * @createdDate - 14/09/2026
 * @createdBy - Abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */

@RestResource(urlMapping = '/OrgDirectoryAPI/*')
global with sharing class OrgDirectoryAPI {
    
    class responseData {
        String successMessage;
        Integer totalPeople;
        Integer totalDepartments;
        Integer totalLocations;
        Integer totalListed;
        Boolean hasMore = false; // Changes made by Surjeet on 22/10/2026
        cursorData nextCursor; // Changes made by Surjeet on 22/10/2026
        List<employeeData> employees = new List<employeeData>();
        List<String> totalDepartmentsNames = new List<String>();
        List<String> totalLocationsNames = new List<String>();
    }
    
    class employeeData {
        String employeeId;
        String employeeName;
        String designation;
        String department;
        String email;
        String phone;
        String location;
        String role;
        String profilePhotoUrl; // Changes made by Surjeet on 22/10/2026
    }
    
    // Changes made by Surjeet on 22/10/2026
    class requestData {
        Integer pageSize;
        String lastRole;
        String lastId;
        String searchTerm;
        String department; // Changes made by Surjeet on 22/10/2026
        String location; // Changes made by Surjeet on 22/10/2026
    }
    class cursorData  {
        String lastRole;
        String lastId;
    }
    
    // Changes made by Surjeet on 22/10/2026
    
    @HttpPost
    global static void getOrganizationDirectory() {
        Integer statusCode = 200;
        Integer errorCode = 400;
        
        try {
            responseData res = new responseData();
            // Set<String> departmentSet = new Set<String>();
            // Set<String> locationSet = new Set<String>();
            
            // List<Contact> employees = [SELECT Id, Name, Designation__c, Work_Department__c, Email, Phone, Work_Location__c, Role_Formula__c FROM Contact WHERE RecordType.DeveloperName = 'Employee' AND Status__c = 'Active' ORDER BY Role_Formula__c ASC NULLS LAST];
            
            
            // Changes made by Surjeet on 22/10/2026
            // 1. Read the request
            String body = RestContext.request.requestBody != null ? RestContext.request.requestBody.toString() : '';
            requestData reqData = String.isBlank(body) ? new requestData() : (requestData) JSON.deserialize(body, requestData.class);
            Integer pageSize = (reqData.pageSize == null || reqData.pageSize < 1) ? 100 : Math.min(reqData.pageSize, 200);
            
            // 2. Base filter (shared by the list query and the count query)
            String baseWhere = ' WHERE RecordType.DeveloperName = \'Employee\' AND Status__c = \'Active\'';
            Map<String, Object> binds = new Map<String, Object>();
            if (String.isNotBlank(reqData.searchTerm)) {
                binds.put('searchTerm', '%' + reqData.searchTerm.trim() + '%');
                baseWhere += ' AND (Name LIKE :searchTerm OR Email LIKE :searchTerm OR Designation__c LIKE :searchTerm OR Role_Formula__c LIKE :searchTerm)';
            }
            if (String.isNotBlank(reqData.department)) {
                binds.put('department', reqData.department);
                baseWhere += ' AND Work_Department__c = :department';
            }
            if (String.isNotBlank(reqData.location)) {
                binds.put('location', reqData.location);
                baseWhere += ' AND Work_Location__c = :location';
            }
            
            // 3. Total for this filter (before the cursor binds are added)
            res.totalPeople = Database.countQueryWithBinds('SELECT COUNT() FROM Contact' + baseWhere, binds, AccessLevel.USER_MODE);
            
            // 4. Page query with the cursor condition
            String soql = 'SELECT Id, Name, Designation__c, Work_Department__c,Personal_Email__c, Email, Phone, Work_Location__c, Role_Formula__c FROM Contact' + baseWhere;
            if (String.isNotBlank(reqData.lastId)) {
                binds.put('lastId', (Id) reqData.lastId);
                if (reqData.lastRole != null) {
                    binds.put('lastRole', reqData.lastRole);
                    soql += ' AND (Role_Formula__c > :lastRole OR (Role_Formula__c = :lastRole AND Id > :lastId) OR Role_Formula__c = null)';
                } else {
                    soql += ' AND Role_Formula__c = null AND Id > :lastId';
                }
            }
            binds.put('fetchSize', pageSize + 1);
            soql += ' ORDER BY Role_Formula__c ASC NULLS LAST, Id ASC LIMIT :fetchSize';
            
            List<Contact> employees = Database.queryWithBinds(soql, binds, AccessLevel.USER_MODE);
            
            // 5. Extra row means a next page exists
            if (employees.size() > pageSize) {
                res.hasMore = true;
                employees.remove(pageSize);
                Contact last = employees[employees.size() - 1];
                res.nextCursor = new cursorData();
                res.nextCursor.lastRole = last.Role_Formula__c;
                res.nextCursor.lastId = String.valueOf(last.Id);
            }
            // Changes made by Surjeet on 22/10/2026
            
            
            List<Schema.PicklistEntry> departmentPicklistEntry = Contact.Work_Department__c.getDescribe().getPicklistValues();
            List<Schema.PicklistEntry> locationPicklistEntry = Contact.Work_Location__c.getDescribe().getPicklistValues();
            for( Schema.PicklistEntry pickListVal : departmentPicklistEntry){
                res.totalDepartmentsNames.add(pickListVal.getLabel());
            }
            for( Schema.PicklistEntry pickListVal : locationPicklistEntry){
                res.totalLocationsNames.add(pickListVal.getLabel());
            }
            
            //Changes made by Surjeet on 22/10/2026
            // One query for all profile photos, one for their public links
            Set<Id> contactIds = new Map<Id, Contact>(employees).keySet();
            Map<Id, Id> contactByVersion = new Map<Id, Id>();
            if (!contactIds.isEmpty()) {
                for (ContentVersion cv : [SELECT Id, FirstPublishLocationId FROM ContentVersion
                                        WHERE Document_Type__c = 'Profile_Photo' AND IsLatest = true
                                        AND FirstPublishLocationId IN :contactIds]) {
                    contactByVersion.put(cv.Id, cv.FirstPublishLocationId);
                }
            }
            Map<Id, String> photoUrlByContact = new Map<Id, String>();
            if (!contactByVersion.isEmpty()) {
                for (ContentDistribution cd : [SELECT ContentVersionId, ContentDownloadUrl
                                            FROM ContentDistribution
                                            WHERE ContentVersionId IN :contactByVersion.keySet()]) {
                    photoUrlByContact.put(contactByVersion.get(cd.ContentVersionId), cd.ContentDownloadUrl);
                }
            }
            //Changes made by Surjeet on 22/10/2026
            
            
            for(Contact employee : employees) {
                // if(!String.isBlank(employee.Work_Department__c)) {
                    //     departmentSet.add(employee.Work_Department__c);
                // }
                
                // if(!String.isBlank(employee.Work_Location__c)) {
                    //     locationSet.add(employee.Work_Location__c);
                // }
                
                employeeData employeeDetails = new employeeData();
                employeeDetails.employeeId = String.valueOf(employee.Id);
                employeeDetails.employeeName = employee.Name;
                employeeDetails.designation = employee.Designation__c;
                employeeDetails.department = employee.Work_Department__c;
                employeeDetails.email = employee.Email == null ? employee.Personal_Email__c : employee.Email;
                employeeDetails.phone = employee.Phone;
                employeeDetails.location = employee.Work_Location__c;
                employeeDetails.role = employee.Role_Formula__c;
                employeeDetails.profilePhotoUrl = photoUrlByContact.get(employee.Id);  // Changes made by Surjeet on 22/10/2026
                
                res.employees.add(employeeDetails);
            }
            
            // res.totalPeople = employees.size();
            res.totalDepartments = res.totalDepartmentsNames.size();
            res.totalLocations = res.totalLocationsNames.size();
            res.totalListed = res.employees.size();
            res.successMessage = 'Organization directory retrieved successfully.';
            
            generateResponse(res, statusCode);
            return;
            
        } catch(Exception e) {
            generateResponse(e.getMessage() + '___' + e.getStackTraceString(), errorCode);
        }
    }
    
    public static void generateResponse(Object messageObj, Integer statusCode) {
        RestContext.response.statusCode = statusCode;
        RestContext.response.responseBody = Blob.valueOf(JSON.serialize(messageObj));
    }
}