/**
 * @description REST API endpoint for Manager Team View
 * @createdDate - 16/09/2026
 * @createdBy - Abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */

@RestResource(urlMapping = '/AssetsManagementAPI/*')
global with sharing class AssetsManagementAPI {
    
    class reqData{
        String employeeId;
    }
    
    class resData{
        String msg;
        List<assetData> listOfAllAssets = new List<assetData>();
    }
    
    class assetData{
        String assetName;
        String category;
        String status;
        String assetTag;
        String serialNumber;
        Date assignedDate;
        String condition;
    }
    
    @HttpPost
    global static void getAssets() {
        
        try {
            
            
            reqData req = (reqData)JSON.deserialize(RestContext.request.requestBody.toString(), reqData.class);
            resData res = new resData();
            if (req != null) {
                if (!String.isBlank(req.employeeId)) {
                    List<Contact> emp = [SELECT Id FROM Contact WHERE Id = :req.employeeId LIMIT 1];
                    if (!emp.isEmpty()) {
                        List<Asset> assets = [SELECT Id,Name,Asset_Category__c,Status,Asset_Tag__c,SerialNumber,Assigned_Date__c,Asset_Condition__c FROM Asset WHERE ContactId = :emp[0].Id];
                        if (!assets.isEmpty()) {
                            
                            for (Asset each : assets) {
                                assetData asset = new assetData();
                                asset.assetName = each.Name;
                                asset.category = each.Asset_Category__c;
                                asset.status = each.Status;
                                asset.assetTag = each.Asset_Tag__c;
                                asset.serialNumber = each.SerialNumber;
                                asset.assignedDate = each.Assigned_Date__c;
                                asset.condition = each.Asset_Condition__c;
                                res.listOfAllAssets.add(asset);
                            }
                            
                            
                            res.msg = 'All assets successfully fetched';
                            generateResponse(res, 200);
                            return;
                        }else {
                            res.msg = 'Employee has no assigned assets';
                            generateResponse(res, 200);
                            return;
                        }
                    }else {
                        res.msg = 'Employee does not exist';
                        generateResponse(res, 400);
                        return;
                        
                    }
                }else {
                    res.msg = 'Provide a Valid Employee Id';
                    generateResponse(res, 400);
                    return;
                }
            }else {
                res.msg = 'Request Null';
                generateResponse(res, 400);
                return;
            }
        } catch (Exception e) {
            
            generateResponse(e.getMessage() +'___'+ e.getStackTraceString(), 400);
            
        }
    }
    
    public static void generateResponse(Object messageObj, Integer statusCode) {
        RestContext.response.statusCode = statusCode;
        RestContext.response.responseBody = Blob.valueOf(JSON.serialize(messageObj));
    }
}