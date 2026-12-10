/**
 * @description REST API ENDPOINT FOR APPROVAL OF LEAVE REQUESTS AND TIMESHEETS
 * @createdDate - 15/10/2026
 * @createdBy - abhay
 *
 */
public class mgmt_ScheduledAiRatingGenerator implements Schedulable {
    public mgmt_ScheduledAiRatingGenerator() {
        
    }
    public void execute(SchedulableContext sc){
        Date today = Date.today();
        Integer currentYear = today.year();
        Review_Cycle_Setting__mdt currentQuarter ;
        // List<Id> employeeIds = new List<Id>();
        List<Set<Id>> employeeIdSets= new List<Set<Id>>();
        // Boolean createNewSet = true;
        
        Map<String, Review_Cycle_Setting__mdt> reviewCycles = Review_Cycle_Setting__mdt.getAll();
        for (String devName : reviewCycles.keySet()) {
            system.debug('Review Cycle Developer Name: ' + devName);
            Review_Cycle_Setting__mdt reviewCycle = reviewCycles.get(devName);
            if(reviewCycle.Active__c && reviewCycle.Review_Forms_Month__c == today.month()) {
                currentQuarter = reviewCycle;
                system.debug('Current Quarter: ' + currentQuarter.DeveloperName);
            }
        }
        
        if (currentQuarter != null) {
            system.debug('Current Quarter: ' + currentQuarter.DeveloperName);
            if (today.day() > currentQuarter.Review_Forms_Submission_Start_Day__c && today.day() < currentQuarter.Review_Forms_Submission_Last_Day__c ) {
                // AggregateResult noOfEmployees = [SELECT COUNT(Id) totalCount FROM Contact WHERE Id NOT IN (SELECT Employee__c FROM Quarterly_AI_Review__c WHERE AI_Review_Quarter__c = :currentQuarter.DeveloperName AND AI_Review_Year__c = :String.valueOf(currentYear))];
                // Integer noOfEmployeesCount = (Integer)noOfEmployees.get('totalCount');
                // system.debug(noOfEmployeesCount);
                List<Contact> employeesWithoutReview = [SELECT Id FROM contact WHERE Id NOT IN (SELECT Employee__c FROM Quarterly_AI_Review__c WHERE AI_Review_Quarter__c = :currentQuarter.DeveloperName AND AI_Review_Year__c = :String.valueOf(currentYear)) LIMIT 10000];
                if(employeesWithoutReview.isEmpty()){
                    System.debug('No employees found without a review for the current quarter.');
                }else if(!employeesWithoutReview.isEmpty()){
                    Set<Id> employeeIdsSet = new Set<Id>();
                    for(Contact emp : employeesWithoutReview){
                        employeeIdsSet.add(emp.Id);
                        if(employeeIdsSet.size() == 2000){
                            Set<Id> copySet = new Set<Id>(employeeIdsSet);
                            employeeIdSets.add(copySet);
                            employeeIdsSet.clear();
                        }
                    }
                    if(!employeeIdsSet.isEmpty()){
                        employeeIdSets.add(employeeIdsSet);
                    }
                    Date startDate = Date.newInstance(currentYear,Integer.valueOf(currentQuarter.Quarter_Start_Month__c),Integer.valueOf(currentQuarter.Quarter_Start_Day__c));
                    Date endDate = Date.newInstance(currentYear,Integer.valueOf(currentQuarter.Quarter_End_Month__c),Integer.valueOf(currentQuarter.Quarter_End_Day__c));
                    for(Set<Id> empSet : employeeIdSets){
                        system.debug('Executing batch for employee set: ' + empSet.size());
                        Database.executeBatch(new mgmt_EmployeeQuarterlyAIRatingBatch(currentQuarter.DeveloperName,String.valueOf(currentYear),startDate,endDate,empSet), 8);
                    }
                }
            }else {
                System.debug('Today is not within the review form submission period for the current quarter.');
            }
        }else {
            System.debug('No active review cycle found for the current month.');
        }
        // Database.executeBatch(new mgmt_EmployeeQuarterlyAIRatingBatch('Q3','2026',Date.newInstance(2026, 6, 30),Date.newInstance(2026, 4, 01)), 8);
        // Database.executeBatch(new mgmt_EmployeeQuarterlyAIRatingBatch('Q3','2026',Date.newInstance(2026, 6, 30),Date.newInstance(2026, 4, 01)), 8);
    }
}