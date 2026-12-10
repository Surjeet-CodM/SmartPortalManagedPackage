/**
* @description - This is the test class for the AssetWarrantyAlerBatch.
* @createdDate - 18/11/2026
* @createdBy - Surjeet
*/
@isTest
public class mgmt_test_AssetWarrantyAlertBatch {
	@isTest
    static void testExecute(){
        Test.startTest();
        System.schedule('Test Warrantly Alert', '0 0 2 * * ?', new AssetWarrantyAlertBatch());
        Test.stopTest();
        
        List<AsyncApexJob> result = [SELECT Id, ApexClass.Name
                                 FROM AsyncApexJob
                                 WHERE JobType = 'BatchApex' AND ApexClass.Name = 'AssetWarrantyAlertBatch'
                                ];
    
    	System.assert(!result.isEmpty());
    }
    
    @isTest
    static void testSecondExecute(){
        Account testAcc = new Account(
            Name = 'Test Account'
        );
        insert testAcc;
        
        Contact testContact = new Contact(
            LastName = 'Test Employee',
            Email = 'testemployee@example.com',
            Personal_Email__c = 'testemployeepersonal@example.com',
            AccountId = testAcc.Id, 
            Status__c = 'Active'
        );

		insert testContact;
        
        Asset testAsset = new Asset(
            Name = 'HpLaptop',
        	Warranty_End_Date__c = Date.today().addDays(20),
            Asset_Category__c = 'Laptop',
            Asset_Condition__c = 'Good',
            Asset_Tag__c = 'AST-00238-09',
            Warranty_Start_Date__c = Date.today(),
            AccountId = testAcc.Id, 
            ContactId = testContact.Id
        );
        
        Asset testAssetSevenDays = new Asset(
            Name = 'HpLaptop',
        	Warranty_End_Date__c = Date.today().addDays(5),
            Asset_Category__c = 'Laptop',
            Asset_Condition__c = 'Good',
            Asset_Tag__c = 'AST-00238-10',
            Warranty_Start_Date__c = Date.today(),
            AccountId = testAcc.Id, 
            ContactId = testContact.Id
        );
        
        Asset testAssetExpire = new Asset(
            Name = 'HpLaptop',
        	Warranty_End_Date__c = Date.today(),
            Asset_Category__c = 'Laptop',
            Asset_Condition__c = 'Good',
            Asset_Tag__c = 'AST-00238-11',
            Warranty_Start_Date__c = Date.today(),
            AccountId = testAcc.Id, 
            ContactId = testContact.Id
        );
        
        insert new List<Asset>{
            testAsset,
            testAssetSevenDays,
            testAssetExpire
        };
        
        Test.startTest();
        Database.executeBatch(new AssetWarrantyAlertBatch());
        Test.stopTest();
        
        List<Asset> result = [SELECT Id, Name, Last_Warranty_Alert__c, Days_To_Warranty_Expiry__c
                            FROM Asset
                            WHERE Id =: testAsset.Id
        					];
        
        System.assertEquals('30 Days', result[0].Last_Warranty_Alert__c);
    }
}