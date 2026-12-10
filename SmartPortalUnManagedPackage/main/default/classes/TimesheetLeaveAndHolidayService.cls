/**
 * @description REST API endpoint send contracts details.
 * @createdDate - 28/07/2026
 * @createdBy - abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
public with sharing class TimesheetLeaveAndHolidayService {
    @TestVisible private static List<Country_Detail__mdt> testCountryDetails;
	@TestVisible private static List<Country_Bank_Holiday__mdt> testHolidays;
    @TestVisible private static List<Leave_Request__c> testLeaves;
    
    public class singleHoliday{
        public String name;
        public String holidayName;
        public Date holidayDate;
        public String countryCode;
    }
    
    // public static List<singleHoliday> getProjectHolidays(String CountryName ,Date startDate ,Date endDate) {
        
        
        //     if (CountryName == null || String.isBlank(CountryName)) {
            //         system.debug('ERROR:::country name is null or blank');
            //         return null;
        //     }
        //     if (endDate == null ) {
            //         endDate = startDate.toStartOfWeek().addDays(6);
        //     }else {
            //         endDate = endDate.addDays(7);
        //     }
        
        //     String devNameCountry = CountryName.replace(' ', '_');
        //     List<Country_Detail__mdt> countryDetail = [SELECT DeveloperName,MasterLabel,ISO_Code__c FROM Country_Detail__mdt WHERE IsActive__c = TRUE AND DeveloperName = :devNameCountry LIMIT 1];
        //     if (countryDetail.isEmpty()) {
            //         system.debug('ERROR:::No ISO Code Found for given Country:::' + CountryName );
            //         return null;
        //     }
        
        //     String countryISOCode = countryDetail[0].ISO_Code__c;
        //     String devNameHoliday =  countryISOCode + '_' + (Date.today().year());
        //     List<Country_Bank_Holiday__mdt> holidays = [SELECT DeveloperName,JSON_Response__c FROM Country_Bank_Holiday__mdt WHERE DeveloperName = :devNameHoliday LIMIT 1];
        //     if (holidays.isEmpty()) {
            //         system.debug('ERROR:::No Holidays Data Found for Country Code:::' + countryISOCode );
            //         return null;
        //     }
        
        //     String JSON_String = holidays[0].JSON_Response__c;
        //     List<singleHoliday> allObjs = (List<singleHoliday>)JSON.deserialize(JSON_String,List<singleHoliday>.class);
        //     List<singleHoliday> thisMonthHolidays = new List<singleHoliday>();
        
        //     for (singleHoliday each : allObjs) {
            //         if (each.holidayDate >= startDate && each.holidayDate <= endDate) {
                
                //             system.debug('LINE____'+ each);
                //             thisMonthHolidays.add(each);
            //         }
        //     }
        //     return  thisMonthHolidays.isEmpty()? null : thisMonthHolidays;
    // }
    
    
    public static Set<Date> getEmployeeLeaves(String empId, Date startDate, Date endDate, String status) {
        
        if(endDate == null) {
            endDate = startDate.toStartOfWeek().addDays(6);
        }
        
        Date monthStartDate = startDate.toStartOfMonth();
        Set<Date> approvedLeaveDates = new Set<Date>();
        List<Leave_Request__c> approvedLeaves = testLeaves != null ? testLeaves : [SELECT Id, Name, Start_Date__c, End_Date__c, Status__c FROM Leave_Request__c WHERE Employee__c = :empId AND Status__c = 'Approved' AND (Start_Date__c >= :monthStartDate OR End_Date__c >= :monthStartDate)];
        
        if(approvedLeaves.isEmpty()) {
            system.debug('ERROR:::No Leave Found for Employee:::' + empId );
            return null;
        }
        
        for (Leave_Request__c leave : approvedLeaves) {
            
            for(Date d = leave.Start_Date__c; d <= leave.End_Date__c; d = d.addDays(1)) {
                approvedLeaveDates.add(d);
            }
            system.debug(leave);
        }
        
        Set<Date> thisWeekApprovedLeaves = new Set<Date>(approvedLeaveDates);
        
        if(status == null || status == 'Draft'){
            
            for(Date d : approvedLeaveDates){
                if(d < startDate || d > endDate){
                    thisWeekApprovedLeaves.remove(d);
                }
            }
            return thisWeekApprovedLeaves.isEmpty()? null : thisWeekApprovedLeaves;
        }else if(status != 'Draft'){
            
            startDate = startDate.addDays(7);
            endDate = startDate.addDays(6);
            
            for(Date d :approvedLeaveDates){
                if(d < startDate || d > endDate){
                    thisWeekApprovedLeaves.remove(d);
                }
            }
            return thisWeekApprovedLeaves.isEmpty()? null : thisWeekApprovedLeaves;
        }
        return thisWeekApprovedLeaves.isEmpty()? null : thisWeekApprovedLeaves;
    }
    
    
    
    public static Map<Date,String> getProjectHolidaysMap(String CountryName ,Date startDate ,Date endDate ,String status) {
        
        
        system.debug('LINE:atStart:: ' + CountryName + ':::' +startDate + ':::' + endDate + ':::' + status);
        if (CountryName == null || String.isBlank(CountryName)) {
            system.debug('ERROR:::country name is null or blank');
            return null;
        }
        
        
        if (endDate == null ) {
            endDate = startDate.toStartOfWeek().addDays(6);
        }
        
        String devNameCountry = CountryName.replace(' ', '_');
        List<Country_Detail__mdt> countryDetail = testCountryDetails != null ? testCountryDetails : [SELECT DeveloperName,MasterLabel,ISO_Code__c FROM Country_Detail__mdt WHERE IsActive__c = TRUE AND DeveloperName = :devNameCountry LIMIT 1];
        if (countryDetail.isEmpty()) {
            system.debug('ERROR:::No ISO Code Found for given Country:::' + CountryName );
            return null;
        }
        
        
        String countryISOCode = countryDetail[0].ISO_Code__c;
        List<String> holidayDevNames = new List<String>();
        
        // THIS CAN BE IMPROVED TO JUST 3 STATEMENSTS
        if(startDate.year() != endDate.year()){
            holidayDevNames.add(countryISOCode + '_' + (startDate.year()));
            holidayDevNames.add(countryISOCode + '_' + (endDate.year()));
        }else{
            holidayDevNames.add(countryISOCode + '_' + (startDate.year()));
        }
        
        List<Country_Bank_Holiday__mdt> holidays = testHolidays != null ? testHolidays : [SELECT DeveloperName,JSON_Response__c FROM Country_Bank_Holiday__mdt WHERE DeveloperName IN :holidayDevNames LIMIT 2];
        if (holidays.isEmpty()) {
            system.debug('ERROR:::No Holidays Data Found for Country Code:::' + countryISOCode );
            return null;
        }else if(holidayDevNames.size() == 2 && holidays.size() != 2 ){
            system.debug('ERROR:::No Holidays Data Found for Country Code:::' + countryISOCode + ' for year:::'  + startDate.year() +' or '+ endDate.year() );
            return null;
        }
        
        Map<Date,String> holidaysMap = new Map<Date,String>();
        Date nextWeekStartDate  = startDate.addDays(7);
        Date nextWeekEndDate = nextWeekStartDate.addDays(6);
        for(Country_Bank_Holiday__mdt holiday : holidays){
            
            String JSON_String = holiday.JSON_Response__c;
            List<singleHoliday> allObjs = (List<singleHoliday>)JSON.deserialize(JSON_String,List<singleHoliday>.class);
            
            system.debug('LINE:beforeFiltering:: ' + holiday.DeveloperName + ':::' +startDate + ':::' + endDate);
            for (singleHoliday each : allObjs) {
                
                if( status == null || status == 'Draft'){
                    if(each.holidayDate >= startDate && each.holidayDate <= endDate){
                        system.debug('LINE:::'+ each);
                        holidaysMap.put(each.holidayDate,each.holidayName);
                    }
                }else if(status != 'Draft'){
                    
                    if(each.holidayDate >= nextWeekStartDate && each.holidayDate <= nextWeekEndDate){
                        system.debug('LINE:::'+ each);
                        holidaysMap.put(each.holidayDate,each.holidayName);
                    }
                }
            }
            system.debug('LINE:atEnd:: ' + holiday.DeveloperName + ':::' +startDate + ':::' + endDate);
            
        }
        return holidaysMap.isEmpty()? null : holidaysMap;
    }
}