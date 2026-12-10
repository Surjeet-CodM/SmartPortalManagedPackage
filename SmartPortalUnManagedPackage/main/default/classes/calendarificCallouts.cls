/**
 * @description Callouts and response saving Class for Calendarific API
 * @createdDate - 25/06/2026
 * @createdBy - Abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
public with sharing class calendarificCallouts {
    
    
    /**
     *  Objects of this class used to store extracted holiday details
     */
    public class holidayDetails{
        
        String name ;
        String holidayName;
        String holidayDate ;
        String countryCode ;
        
    }
    
    
    /**
     *  metadata Container that stores all metadata records to deploy
     */
    public static Metadata.DeployContainer metadataBox = new Metadata.DeployContainer();
    
    
    /**
     *  Method to fetch and Store Bank Holidays
     */
    public static void getHolidays(){
        
        Integration_API__mdt calendraficAPIData = Integration_API__mdt.getInstance('Calendarific_API');
        List<String> countryCodes = calendraficAPIData.Country_Codes__c.split(',') ;
        String currentYear = (Date.Today().year()).toString();
        
        
        for(String holidaysCountryCode : countryCodes){
            
            String API_URL = calendraficAPIData.api_URL__c;
            API_URL += calendraficAPIData.api_Key__c;
            API_URL += '&country=' + holidaysCountryCode;
            API_URL += '&year=' + currentYear;
            
            /**
             *   Making Http Callout to Calendarific API and storing Response
             */
            HttpRequest req = new HttpRequest();
            req.setEndpoint(API_URL);
            req.setMethod('GET');
            
            Http httpcall = new http();
            HttpResponse res = httpcall.send(req);
            
            
            /**
             *   Mapping Http Response from Calendarific API into Map<String,Object>
             */
            Map<String,Object> metaResponse = (Map<String,Object>)JSON.deserializeUntyped(res.getBody().toString());
            Map<String,Object> responseData = (Map<String,Object>)metaResponse.get('response');
            List<Object> holidaysObjList = (List<Object>)responseData.get('holidays');
            
            
            /**
             *   Created variables for later use
             */
            Map<String,Object> eachHolidayMap = new Map<String,Object>();
            Map<String,Object> eachHolidayDateMap = new Map<String,Object>();
            Map<String,Object> eachHolidayCountryMap = new Map<String,Object>();
            
            Set<String> allDatesSet = new Set<String>();
            List<holidayDetails> allBankHolidays = new List<holidayDetails>();
            
            String nameString ;
            String holidayDateString ;
            String countryCodeString ;
            
            
            /**
             *   Looping over the list of Holiday Object in API response
             */
            for(Object eachHolidayObj : holidaysObjList){
                
                holidayDetails eachPublicHoliday = new holidayDetails();
                
                
                /**
                 *   Extracting Holiday Details for each Holiday in holidays List of type Object
                 */
                eachHolidayMap = (Map<String,Object>)eachHolidayObj;
                eachHolidayDateMap = (Map<String,Object>)eachHolidayMap.get('date');
                eachHolidayCountryMap = (Map<String,Object>)eachHolidayMap.get('country');
                
                
                nameString = (String)eachHolidayMap.get('name');
                holidayDateString = (String)eachHolidayDateMap.get('iso');
                countryCodeString = (String)eachHolidayCountryMap.get('id');
                
                
                /**
                 *  if holiday date is already added in the List of all public holidays after sorting, add current holiday details in loop to the existing holiday date
                 */
                if(allDatesSet.contains(holidayDateString)){
                    
                    for(holidayDetails eachInList : allBankHolidays ){
                        
                        if(eachInList.name == holidayDateString + countryCodeString){
                            
                            eachInList.holidayName += ', ' + nameString;
                            
                        }
                    }
                }else{
                    
                    /**
                     *  else add the date to allDates set, store extracted details in new holidayDetails class's object and add the object to allBankHolidays List
                     */
                    allDatesSet.add(holidayDateString);
                    
                    eachPublicHoliday.name = holidayDateString + countryCodeString;
                    eachPublicHoliday.holidayName = nameString ;
                    eachPublicHoliday.holidayDate = holidayDateString;
                    eachPublicHoliday.countryCode = countryCodeString;
                    
                    allBankHolidays.add(eachPublicHoliday);
                }
                
            }
            
            /**
             *  calling method to create metadata records and store in container
             */
            system.debug('Line1___________' + JSON.serialize(allBankHolidays));
            createHolidaysMetadata(JSON.serialize(allBankHolidays), holidaysCountryCode, currentYear);
            
        }
        
        /**
         *  deploying the metadata Container
         */
        ID metadataJobId = Metadata.Operations.enqueueDeployment(metadataBox, new calendarificCallback());
    }
    
    
    
    /**
     * @description: method to create "Country_Bank_Holiday__mdt" Metadata Records using salesforce Metadata API
     *
     * @parameters: takes 3 Strings as parameters 1st one is the JsonResponse from calendrific API after Filtering,
     *              second string is the ISO code of the Country whose public holidays are in API response
     *              third string is the current year
     *
     */
    public static void createHolidaysMetadata(String responseJSON, String countryCode,String year){
        
        Metadata.CustomMetadataValue responseField = new Metadata.CustomMetadataValue();
        responseField.field = 'JSON_Response__c';
        responseField.value = responseJSON ;
        
        Metadata.CustomMetadataValue yearField = new Metadata.CustomMetadataValue();
        yearField.field = 'Year__c';
        yearField.value = year;
        
        Metadata.CustomMetadata mdtHoliday = new Metadata.CustomMetadata();
        mdtHoliday.fullname = 'Country_Bank_Holiday__mdt.' + countryCode + '_' + year ;
        mdtHoliday.label = countryCode;
        mdtHoliday.values.add(responseField);
        mdtHoliday.values.add(yearField);
        
        metadataBox.addMetadata(mdtHoliday);
    }
    
}