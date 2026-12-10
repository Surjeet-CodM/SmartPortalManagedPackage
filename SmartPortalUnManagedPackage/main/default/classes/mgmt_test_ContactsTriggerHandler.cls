/**
* @description Trigger Handler for Contact Object
* @createdDate - 16/11/2026
* @createdBy - abhay
* @LastModifiedDate -
* @LastModifiedBy -
*/

@IsTest
private class mgmt_test_ContactsTriggerHandler {
    
    private static Id employeeRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName().get('Employee').getRecordTypeId();
    
    private static Contact createEmployee(String firstName, String lastName, String email, String personalEmail) {
        return new Contact(
            FirstName = firstName,
            LastName = lastName,
            Email = email,
            Status__c = 'Active',
            Personal_Email__c = personalEmail,
            RecordTypeId = employeeRecordTypeId
        );
    }
    
    @TestSetup
    static void setupData() {
        List<Contact> employees = new List<Contact>();
        
        employees.add(createEmployee('Test', 'Employee1', 'employee1@test.com', 'personal1@test.com'));
        employees.add(createEmployee('Test', 'Employee2', 'employee2@test.com', 'personal2@test.com'));
        
        insert employees;
    }
    
    // Test successful insertion with unique emails
    @IsTest
    static void testInsertUniqueEmails() {
        Contact employee = createEmployee('New', 'Employee', 'newemployee@test.com', 'newpersonal@test.com');
        
        Test.startTest();
        insert employee;
        Test.stopTest();
        
        System.assertNotEquals(null, employee.Id);
    }
    
    // Test duplicate emails within the same insert transaction
    @IsTest
    static void testInsertDuplicateEmailsInSameBatch() {
        List<Contact> employees = new List<Contact>();
        
        employees.add(createEmployee('New', 'Employee1', 'duplicate@test.com', 'personal3@test.com'));
        employees.add(createEmployee('New', 'Employee2', 'DUPLICATE@test.com', 'personal4@test.com'));
        
        Test.startTest();
        Database.SaveResult[] results = Database.insert(employees, false);
        Test.stopTest();
        
        System.assertEquals(false, results[1].isSuccess());
    }
    
    // Test work email already registered in database
    @IsTest
    static void testInsertExistingWorkEmail() {
        Contact employee = createEmployee('New', 'Employee', 'employee1@test.com', 'unique@test.com');
        
        Test.startTest();
        Database.SaveResult result = Database.insert(employee, false);
        Test.stopTest();
        
        System.assertEquals(false, result.isSuccess());
    }
    
    // Test personal email already registered in database
    @IsTest
    static void testInsertExistingPersonalEmail() {
        Contact employee = createEmployee('New', 'Employee', 'unique@test.com', 'personal1@test.com');
        
        Test.startTest();
        Database.SaveResult result = Database.insert(employee, false);
        Test.stopTest();
        
        System.assertEquals(false, result.isSuccess());
    }
    
    // Test successful update with unique email
    @IsTest
    static void testUpdateUniqueEmails() {
        Contact employee = [
            SELECT Id, Email, Personal_Email__c
            FROM Contact
            WHERE Email = 'employee1@test.com'
            LIMIT 1
        ];
        
        employee.Email = 'updated@test.com';
        employee.Personal_Email__c = 'updatedpersonal@test.com';
        
        Test.startTest();
        update employee;
        Test.stopTest();
        
        Contact updatedEmployee = [
            SELECT Email, Personal_Email__c
            FROM Contact
            WHERE Id = :employee.Id
        ];
        
        System.assertEquals('updated@test.com', updatedEmployee.Email);
        System.assertEquals('updatedpersonal@test.com', updatedEmployee.Personal_Email__c);
    }
    
    // Test updating work email to another employee's work email
    @IsTest
    static void testUpdateDuplicateWorkEmail() {
        Contact employee = [
            SELECT Id, Email
            FROM Contact
            WHERE Email = 'employee1@test.com'
            LIMIT 1
        ];
        
        employee.Email = 'employee2@test.com';
        
        Test.startTest();
        Database.SaveResult result = Database.update(employee, false);
        Test.stopTest();
        
        System.assertEquals(false, result.isSuccess());
    }
    
    // Test updating work email to another employee's personal email
    @IsTest
    static void testUpdateDuplicatePersonalEmailAsWorkEmail() {
        Contact employee = [
            SELECT Id, Email
            FROM Contact
            WHERE Email = 'employee1@test.com'
            LIMIT 1
        ];
        
        employee.Email = 'personal2@test.com';
        
        Test.startTest();
        Database.SaveResult result = Database.update(employee, false);
        Test.stopTest();
        
        System.assertEquals(false, result.isSuccess());
    }
    
    // Test updating personal email to another employee's work email
    @IsTest
    static void testUpdateDuplicateWorkEmailAsPersonalEmail() {
        Contact employee = [
            SELECT Id, Personal_Email__c
            FROM Contact
            WHERE Email = 'employee1@test.com'
            LIMIT 1
        ];
        
        employee.Personal_Email__c = 'employee2@test.com';
        
        Test.startTest();
        Database.SaveResult result = Database.update(employee, false);
        Test.stopTest();
        
        System.assertEquals(false, result.isSuccess());
    }
    
    // Test updating personal email to another employee's personal email
    @IsTest
    static void testUpdateDuplicatePersonalEmail() {
        Contact employee = [
            SELECT Id, Personal_Email__c
            FROM Contact
            WHERE Email = 'employee1@test.com'
            LIMIT 1
        ];
        
        employee.Personal_Email__c = 'personal2@test.com';
        
        Test.startTest();
        Database.SaveResult result = Database.update(employee, false);
        Test.stopTest();
        
        System.assertEquals(false, result.isSuccess());
    }
    
    // Test case-insensitive duplicate email on update
    @IsTest
    static void testUpdateCaseInsensitiveDuplicate() {
        Contact employee = [
            SELECT Id, Email
            FROM Contact
            WHERE Email = 'employee1@test.com'
            LIMIT 1
        ];
        
        employee.Email = 'EMPLOYEE2@TEST.COM';
        
        Test.startTest();
        Database.SaveResult result = Database.update(employee, false);
        Test.stopTest();
        
        System.assertEquals(false, result.isSuccess());
    }
    
    // Test unchanged email does not generate duplicate error
    @IsTest
    static void testUpdateWithoutChangingEmails() {
        Contact employee = [
            SELECT Id, Email, Personal_Email__c
            FROM Contact
            WHERE Email = 'employee1@test.com'
            LIMIT 1
        ];
        
        Test.startTest();
        update employee;
        Test.stopTest();
        
        System.assertNotEquals(null, employee.Id);
    }
    
    // Test non-Employee contacts are excluded
    @IsTest
    static void testNonEmployeeContact() {
        Id otherRecordTypeId;
        
        for (Schema.RecordTypeInfo info : Schema.SObjectType.Contact.getRecordTypeInfos()) {
            if (info.isAvailable() && info.getDeveloperName() != 'Employee' && !info.isMaster()) {
                otherRecordTypeId = info.getRecordTypeId();
                break;
            }
        }
        
        if (otherRecordTypeId == null) {
            return;
        }
        
        Contact contactRecord = new Contact(
            LastName = 'Non Employee',
            Email = 'employee1@test.com',
            RecordTypeId = otherRecordTypeId
        );
        
        Test.startTest();
        insert contactRecord;
        Test.stopTest();
        
        System.assertNotEquals(null, contactRecord.Id);
    }
}