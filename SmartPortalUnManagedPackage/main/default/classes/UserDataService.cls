/**
 * @description - Service class handling business logic for User Data API.
 * @createdDate 06/05/2026
 * @createdBy Aditya Rai
 * @LastModifiedDate 18/05/2026
 * @LastModifiedBy Aditya Rai
 */
public class UserDataService {
    
    
    /**
     * @description - this methods is returning office IP.
     */
    public static String fetchOfficeIP() {
        
        Office_IP_Address__mdt officeIp = Office_IP_Address__mdt.getInstance('Office_IP');
        return officeIp != null ? officeIp.Office_IP__c : null;
        
    }
    
    
    /**
     * @description - querying Employee Salaries, Leave Balance and Contact object and returning userData.
     */
    public static Contact getContactByEmail(String email) {
        
        List<Contact> userData = [SELECT Id, Name,  Email, Personal_Email__c, Phone,Manager__r.Name,Status__c,Manager__c, Join_Date__c,
                            Work_Location__c, Work_Department__c, Work_Mode__c, Job_Type__c, Designation__c,Gender__c,Blood_Group__c,Work_Start_Time__c,Work_End_Time__c,
                            Marital_Status__c,Date_of_Birth__c,Nationality__c,OtherAddress,MailingAddress,Employee_Code__c,Role_Formula__c,
                            Bank_Account_Number__c,PAN__c,Aadhar_Number__c,UAN_Universal_Account_Number__c, Bank_Account_Holder_Name__c,IFSC_Code__c, Bank_Name__c,
                            Salary__c, Basic_Salary__c, House_Rent_Allowance__c, Dearness_Allowance__c,TDS__c,Medical_Claim__c,EPF__c,CTC__c,
                            (SELECT Total_Leaves__c, Remaining_Leaves__c, Leaves_used__c FROM Leave_Balance__r Limit 1)
                            FROM Contact WHERE Email = :email OR Personal_Email__c =: email LIMIT 1];
        return userData.isEmpty()? null : userData[0];
        
    }

    public static Contact getContactById(String contactId) {
    if (String.isBlank(contactId)) return null;
    Id cid;
    try {
        cid = Id.valueOf(contactId);
    } catch (Exception e) {
        return null;
    }
    if (cid.getSObjectType() != Contact.SObjectType) return null;
    List<Contact> rows = [SELECT Id, Name, Status__c, Manager__c, Join_Date__c, Role_Formula__c
                          FROM Contact WHERE Id = :cid LIMIT 1];
    return rows.isEmpty() ? null : rows[0];
}
    
    
    /**
     * @description - querying Employee Assigned Projects, and returning as List of String.
     */
    public static String assignedProject(Id contactId){
        
        List<ProjectAssignment__c>  workingProjects = [SELECT Project__c,Project__r.Name 
                                                       FROM ProjectAssignment__c 
                                                       WHERE Employee__c =: contactId];
        List<String> allProjects = new List<String>();
        for(ProjectAssignment__c temp: workingProjects){allProjects.add(temp.Project__r.Name);}
        
        return allProjects.isEmpty()?null:allProjects.toString();
        
    }
    
    
    /**
     * @description - querying Total leaves, Remaining Leaves and Leave Balance from Leave Balance object and returning leaveBalanceObj.
     */
    public static Leave_Balance__c LeaveBalance(Id userDataId){
        
        List<Leave_Balance__c> leaveBalanceObj = [Select Total_Leaves__c, Leaves_used__c, Remaining_Leaves__c From
                                            Leave_Balance__c Where Employee__c = :userDataId
                                            ORDER BY LastModifiedDate DESC 
                                            LIMIT 1
                                            ];
        return leaveBalanceObj.isEmpty()? new Leave_Balance__c():leaveBalanceObj[0];
        
    }
    
    
    /**
     * @description - querying Leave Request object.
     */
    public static Boolean isEmployeeOnLeave(Id contactId) {
        
        // Checks approved leave for today's date
        List<Leave_Request__c> leaveList = [SELECT Id,Status__c,Start_Date__c,End_Date__c,Employee__c,Leave_Approver__C FROM Leave_Request__c  WHERE Employee__c = :contactId AND Status__c = 'Approved' 
                                            AND Start_Date__c <= :Date.today() AND End_Date__c >= :Date.today() LIMIT 1];
        system.debug(leaveList);
        return !leaveList.isEmpty();
        
    }
    
    
    /**
     * @description - Returns Department picklist label.
     */
    public static String getDepartmentLabel(Schema.SObjectField field, String value) {
        
        for (Schema.PicklistEntry pe : field.getDescribe().getPicklistValues()) {
            if (pe.getValue() == value) {
                return pe.getLabel();
            }
        }
        return value;
        
    }
}