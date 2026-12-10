/**
 * @description - Test class build for AttendanceCheckoutReminderBatch.
 * @createdDate - 30/09/2026
 * @createdBy - Surjeet
 */
@isTest
public class mgmt_test_AttenCheckoutReminderBatch{
    @isTest
    static void testExecute(){
        Test.startTest();
        System.schedule('AttendanceCheckoutReminder', '0 0 2 * * ?', new AttendanceCheckoutReminderBatch());
        Test.stopTest();
        
        List<AsyncApexJob> result = [SELECT Id, ApexClass.Name
                                     FROM AsyncApexJob
            						 WHERE JobType = 'BatchApex' AND ApexClass.Name = 'AttendanceCheckoutReminderBatch'
        							];
        
        System.assert(!result.isEmpty());
    }
    
    @isTest
    static void testExecuteSecond(){
        Account testAcc = new Account(
            Name = 'Test Account'
        );
        insert testAcc;
        
        Contact testManager = new Contact(
            LastName = 'Test Employee',
            Email = 'testemployee12@example.com',
            Personal_Email__c = 'testemployeepersonal12@example.com',
            AccountId = testAcc.Id,
            Status__c = 'Active'
        );
        
        insert testManager;
        
        Contact testHr = new Contact(
            LastName = 'Test Employee',
            Email = 'testemployee123@example.com',
            Personal_Email__c = 'testemployeepersonal123@example.com',
            AccountId = testAcc.Id,
            Status__c = 'Active'
        );
        
        insert testHr;
        
        Contact testContact1 = new Contact(
            LastName = 'Test Employee1',
            Email = 'testemployee@example.com10987',
            Personal_Email__c = 'testemployeepersonal10987@example.com',
            AccountId = testAcc.Id,
            Status__c = 'Active',
            Manager__c = testManager.Id,
            HR_Manager__c = testHr.Id,
            Missed_Checkout_Count__c = 1
        );
        
        Contact testContact2 = new Contact(
            LastName = 'Test Employee2',
            Email = 'testemployee@example13456.com',
            Personal_Email__c = 'testemployeepersonal13456@example.com',
            AccountId = testAcc.Id,
            Status__c = 'Active',
            Manager__c = testManager.Id,
            HR_Manager__c = testHr.Id,
            Missed_Checkout_Count__c = 2
        );
        
        Contact testContact3 = new Contact(
            LastName = 'Test Employee3',
            Email = 'testemployee@example12345.com',
            Personal_Email__c = 'testemployeepersonal@example12345.com',
            AccountId = testAcc.Id,
            Status__c = 'Active',
            Manager__c = testManager.Id,
            HR_Manager__c = testHr.Id,
            Missed_Checkout_Count__c = 3
        );
        
        Contact testContact4 = new Contact(
            LastName = 'Test Employee3',
            AccountId = testAcc.Id,
            Status__c = 'Active',
            Manager__c = testManager.Id,
            HR_Manager__c = testHr.Id,
            Missed_Checkout_Count__c = 2
        );
        
        Contact testContact5 = new Contact(
            LastName = 'Test Employee3',
            Email = 'testemployee@example12345adsfsa.com',
            Personal_Email__c = 'testemployeepersonal@example1234adf5.com',
            AccountId = testAcc.Id,
            Status__c = 'Active',
            Manager__c = testManager.Id,
            Missed_Checkout_Count__c = 2
        );
        
        Contact testContact6 = new Contact(
            LastName = 'Test Employee3',
            Email = 'testemployee@example12345fadsf.com',
            Personal_Email__c = 'testemployeepersonal@example12345afdasd.com',
            AccountId = testAcc.Id,
            Status__c = 'Active',
            HR_Manager__c = testHr.Id,
            Missed_Checkout_Count__c = 2
        );
        Contact testContact7 = new Contact(
            LastName = 'Test Employee3',
            Email = 'testemployee@exasdmple12345.com',
            Personal_Email__c = 'testesdfmployeepersonal@example12345.com',
            AccountId = testAcc.Id,
            Status__c = 'Active',
            Manager__c = testManager.Id,
            HR_Manager__c = testHr.Id,
            Missed_Checkout_Count__c = 4
        );
        
        insert new List<Contact>{
            testContact1,
            testContact2,
            testContact3,
            testContact4,
            testContact5,
            testContact6,
            testContact7
        };
        
        List<Attendance_Log__c> testAttendance = new List<Attendance_Log__c>{
            new Attendance_Log__c(
               	Date__c = Date.today(),
               	Employee__c = testContact1.Id,
               	Clock_Out_Time__c = null
            ),
            new Attendance_Log__c(
                Date__c = Date.today(),
                Employee__c = testContact2.Id,
                Clock_Out_Time__c = null
            ),
            new Attendance_Log__c(
                Date__c = Date.today(),
                Employee__c = testContact3.Id,
                Clock_Out_Time__c = null
            ),
            new Attendance_Log__c(
                Date__c = Date.today(),
                Employee__c = testContact4.Id,
                Clock_Out_Time__c = null
            ),
            new Attendance_Log__c(
                Date__c = Date.today(),
                Employee__c = testContact5.Id,
                Clock_Out_Time__c = null
            ),
            new Attendance_Log__c(
                Date__c = Date.today(),
                Employee__c = testContact6.Id,
                Clock_Out_Time__c = null
            )
         };
        
        insert testAttendance;
        
        test.startTest();
        Database.executeBatch(new AttendanceCheckoutReminderBatch());
		test.stopTest();    
        
        List<Contact> result = [SELECT Id, Missed_Checkout_Count__c
                                FROM Contact
                                WHERE Id IN :new Set<Id>{testContact1.Id,testContact2.Id,testContact3.Id}
                               ];
        
        System.assertEquals(2, result[0].Missed_Checkout_Count__c);
        System.assertEquals(3, result[1].Missed_Checkout_Count__c);
        System.assertEquals(0, result[2].Missed_Checkout_Count__c);
        
    }
}