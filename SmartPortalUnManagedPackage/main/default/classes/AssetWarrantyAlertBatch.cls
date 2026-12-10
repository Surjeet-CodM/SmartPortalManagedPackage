/**
* @description - THIS BATCH TRIGGERS EMAIL IF THE WARRANTY OF ANY OBJECT IS GOING TO EXPIRE.
* @createdDate - 30/09/2026
* @createdBy - Surjeet
*/
global class AssetWarrantyAlertBatch implements Database.Batchable<SObject>, Schedulable {
    
    private static final String IT_GROUP_DEV_NAME = 'IT_Team';
    private static final String ORG_WIDE_SENDER_NAME = '';
    
    // ============================================
    // SCHEDULABLE
    // ============================================
    global void execute(SchedulableContext sc) {        
        Database.executeBatch(new AssetWarrantyAlertBatch(),200);
    }
    
    // ============================================
    // BATCH START
    // ============================================
    global Database.QueryLocator start(Database.BatchableContext bc) {
        
        return Database.getQueryLocator([SELECT Id,Name,ContactId,Contact.Name,Contact.Personal_Email__c,Contact.Email,
                                         Asset_Tag__c,SerialNumber,Asset_Condition__c,Assigned_Date__c,Warranty_End_Date__c,
                                         Days_To_Warranty_Expiry__c,Last_Warranty_Alert__c
                                         FROM Asset WHERE Warranty_End_Date__c != NULL
                                        ]);
    }
    
    // ============================================
    // BATCH EXECUTE
    // ============================================
    global void execute(Database.BatchableContext bc,List<SObject> scope) {
        
        List<Asset> assetsToUpdate =new List<Asset>();
        List<Messaging.SingleEmailMessage> emails =new List<Messaging.SingleEmailMessage>();
        
        List<String> itEmails =getItTeamEmails();
        Id orgWideId =getOrgWideSenderId();
        for (SObject obj : scope) {
            
            Asset asset =(Asset)obj;
            Decimal daysToExpiry =asset.Days_To_Warranty_Expiry__c;
            String lastAlert =asset.Last_Warranty_Alert__c;
            if (daysToExpiry == null) {
                continue;
            }
            String alertType = null;
            
            if (daysToExpiry <= 30 && daysToExpiry > 7 &&(lastAlert == null || lastAlert == 'None')) {
                alertType = '30 Days';
            }
            
            else if (daysToExpiry <= 7 && daysToExpiry > 0 &&(lastAlert == null ||lastAlert == 'None' || lastAlert == '30 Days')) {
                alertType = '7 Days';
            }
            
            else if (daysToExpiry <= 0 && lastAlert != 'Expired') {
                alertType = 'Expired';
            }
            
            if (alertType == null) {
                continue;
            }
            
            List<String> recipients =new List<String>();
            
            
            // Employee email
            if (asset.ContactId != null) {
                String employeeEmail;
                if (asset.Contact.Personal_Email__c != null) {
                    employeeEmail =asset.Contact.Personal_Email__c;
                } else {
                    employeeEmail =asset.Contact.Email;
                }
                if (employeeEmail != null) {
                    recipients.add(employeeEmail);
                }
            }
            // IT Team emails
            for (String itEmail : itEmails) {
                if (itEmail != null && !recipients.contains(itEmail)) {
                    recipients.add(itEmail);
                }
            }
            // No recipients
            if (recipients.isEmpty()) {
                System.debug('Recipients: ' + recipients);
                continue;
            }
            
            // ============================================
            // CREATE HTML EMAIL
            // ============================================
            Messaging.SingleEmailMessage email =new Messaging.SingleEmailMessage();
            email.setToAddresses(recipients);
            email.setSubject(buildSubject(asset,alertType));
            email.setHtmlBody(buildHtmlBody(asset,alertType,daysToExpiry));
            email.setSaveAsActivity(false);
            
            if (orgWideId != null) {
                email.setOrgWideEmailAddressId(orgWideId);
            }
            emails.add(email);
            
            // Mark alert
            asset.Last_Warranty_Alert__c =alertType;
            assetsToUpdate.add(asset);
        }
        
        
        // ============================================
        // SEND EMAILS
        // ============================================
        if (!emails.isEmpty()) {
            Messaging.SendEmailResult[] results = Messaging.sendEmail(emails,false);
            for (Messaging.SendEmailResult result :results) {
                if (!result.isSuccess()) {
                    for (Messaging.SendEmailError error :result.getErrors()) {
                        System.debug('Warranty Email Error: ' +error.getMessage());
                    }
                }
            }
        }
        
        
        // ============================================
        // UPDATE ASSETS
        // ============================================
        if (!assetsToUpdate.isEmpty()) {
            Database.update(assetsToUpdate,false);
        }
    }
    
    
    // ============================================
    // BATCH FINISH
    // ============================================
    global void finish(Database.BatchableContext bc) {        
        System.debug('Asset Warranty Alert Batch completed.');
    }
    
    
    // ============================================
    // SUMMARY TEXT
    // ============================================
    private static String getSummary(String alertType) {
        if (alertType == 'Expired') {
            return 'This is to inform you that the warranty for the asset below has expired.';
        }
        if (alertType == '7 Days') {
            return 'This is an urgent reminder that the warranty for the asset below will expire within the next 7 days.';
        }
        return 'This is a reminder that the warranty for the asset below will expire within the next 30 days.';
    }
    
    
    // ============================================
    // ACTION TEXT
    // ============================================
    private static String getAction(String alertType) {
        if (alertType == 'Expired') {            
            return 'Please review the asset and decide whether a warranty renewal or replacement is required.';
        }
        if (alertType == '7 Days') {            
            return 'Please arrange for a warranty renewal or replacement as soon as possible.';
        }
        return 'Please review the asset and plan for a warranty renewal or replacement if required.';
    }
    
    
    // ============================================
    // FORMAT DATE
    // ============================================
    private static String formatDate(Date d) {
        return DateTime.newInstance(d,Time.newInstance(0, 0, 0, 0)).format('dd MMM yyyy');
    }
    
    
    // ============================================
    // ORG-WIDE EMAIL
    // ============================================
    private static Id getOrgWideSenderId() {
        if (String.isBlank(ORG_WIDE_SENDER_NAME)) {
            return null;
        }
        
        List<OrgWideEmailAddress> owa = [SELECT Id FROM OrgWideEmailAddress WHERE DisplayName = :ORG_WIDE_SENDER_NAME LIMIT 1];
        if (owa.isEmpty()) {
            return null;
        }
        return owa[0].Id;
    }
    
    // ============================================
    // GET IT TEAM EMAILS
    // ============================================
    private List<String> getItTeamEmails() {
        
        List<String> emailList =new List<String>();
        List<Group> itGroups = [SELECT Id,DeveloperName,Name FROM Group
                                WHERE DeveloperName = :IT_GROUP_DEV_NAME AND Type = 'Regular' LIMIT 1
                               ];
        
        if (itGroups.isEmpty()) {
            return emailList;
        }
        
        Set<Id> userIds =new Set<Id>();
        
        for (GroupMember member :[SELECT UserOrGroupId FROM GroupMember WHERE GroupId = :itGroups[0].Id]) {
            if (String.valueOf(member.UserOrGroupId).startsWith('005')) {
                userIds.add(member.UserOrGroupId);
            }
        }
        if (userIds.isEmpty()) {
            return emailList;
        }
        for (User u :[SELECT Id,Name,Email FROM User WHERE Id IN :userIds AND IsActive = true ]) {
            if (u.Email != null && !emailList.contains(u.Email)) {
                emailList.add(u.Email);
            }
        }
        return emailList;
    }
    
    
    // ============================================
    // EMAIL SUBJECT
    // ============================================
    private static String buildSubject(Asset asset,String alertType) {
        if (alertType == 'Expired') {return 'Warranty Expired: ' +asset.Name;}
        if (alertType == '7 Days') {
            return 'Action Required: Warranty Expires in 7 Days - ' + asset.Name;
        }
        return 'Reminder: Warranty Expires in 30 Days - ' + asset.Name;
    }
    
    
    // ============================================
    // HTML EMAIL BODY
    // ============================================
    private static String buildHtmlBody(Asset asset,String alertType,Decimal daysToExpiry) {
        
        String employeeName ='there';
        if (asset.ContactId != null && asset.Contact.Name != null) {
            employeeName = asset.Contact.Name;
        }
        Integer days =daysToExpiry.intValue();
        String daysText;
        
        if (days > 0) {
            daysText =days +(days == 1 ? ' day' : ' days') +' remaining';
        } else if (days == 0) {
            daysText ='Expires today';
        } else {
            Integer ago =Math.abs(days);
            daysText ='Expired ' +ago +(ago == 1 ? ' day' : ' days') +' ago';
        }
        String status ='Assigned';
        String warrantyEndDate = '-';
        if (asset.Warranty_End_Date__c != null) {            
            warrantyEndDate =formatDate(asset.Warranty_End_Date__c);
        }
        
        String assetTag =asset.Asset_Tag__c != null? asset.Asset_Tag__c: '-';
        
        String serialNumber =asset.SerialNumber != null? asset.SerialNumber: '-';
        
        String condition =asset.Asset_Condition__c != null? asset.Asset_Condition__c: '-';
        
        String assignedDate =asset.Assigned_Date__c != null? String.valueOf(asset.Assigned_Date__c): '-';
        
        
        // --------------------------------------------
        // RETURN HTML
        // --------------------------------------------
        return
            '<html>' +
            '<head>' +
            '<title>Asset Warranty Alert</title>' +
            '</head>' +
            
            '<body style="margin:0;padding:0;background-color:#f4f7fb;font-family:Arial, sans-serif;color:#1f2937;">' +
            
            '<table border="0" cellpadding="0" cellspacing="0" style="background-color:#f4f7fb;" width="100%">' +
            
            '<tr>' +
            
            '<td align="center">' +
            
            '<table border="0" cellpadding="0" cellspacing="0" style="max-width:600px;width:100%;background-color:#ffffff;border-radius:16px;overflow:hidden;" width="600">' +
            
            
            // HEADER
            '<tr>' +
            
            '<td style="background-color:#182b49;padding:28px 35px;">' +
            
            '<table border="0" cellpadding="0" cellspacing="0" width="100%">' +
            
            '<tr>' +
            
            '<td>' +
            
            '<div style="font-size:24px;font-weight:bold;color:#ffffff;">MyCoda</div>' +
            
            '<div style="font-size:13px;color:#cbd5e1;margin-top:5px;">Smart Portal</div>' +
            
            '</td>' +
            
            '<td align="right">' +
            
            '<div style="background-color:#2f80ed;color:#ffffff;padding:9px 14px;border-radius:20px;font-size:12px;font-weight:bold;width:100px;text-align:center;">ASSET UPDATE</div>' +
            
            '</td>' +
            
            '</tr>' +
            
            '</table>' +
            
            '</td>' +
            
            '</tr>' +
            
            
            // TITLE
            '<tr>' +
            
            '<td style="padding:35px 35px 15px 35px;">' +
            
            '<div style="font-size:26px;font-weight:bold;color:#172033;">Asset Warranty Alert</div>' +
            
            '<div style="font-size:15px;line-height:24px;color:#64748b;margin-top:12px;">Hello ' +
            employeeName +
            ',</div>' +
            
            '<div style="font-size:15px;line-height:24px;color:#64748b;margin-top:8px;">' +
            
            getSummary(alertType) +
            
            '</div>' +
            
            '</td>' +
            
            '</tr>' +
            
            
            // STATUS
            '<tr>' +
            
            '<td style="padding:15px 35px 10px 35px;">' +
            
            '<table border="0" cellpadding="0" cellspacing="0" style="background-color:#eef6ff;border:1px solid #d7e9ff;border-radius:12px;" width="100%">' +
            
            '<tr>' +
            
            '<td style="padding:18px 20px;">' +
            
            '<div style="font-size:12px;color:#64748b;text-transform:uppercase;font-weight:bold;">Warranty Status</div>' +
            
            '<div style="font-size:16px;color:#1769aa;font-weight:bold;margin-top:4px;">' +
            
            alertType +
            
            '</div>' +
            
            '</td>' +
            
            '</tr>' +
            
            '</table>' +
            
            '</td>' +
            
            '</tr>' +
            
            
            // ASSET DETAILS
            '<tr>' +
            
            '<td style="padding:25px 35px 10px 35px;">' +
            
            '<div style="font-size:18px;font-weight:bold;color:#172033;margin-bottom:15px;">Asset Details</div>' +
            
            '<table border="0" cellpadding="0" cellspacing="0" style="border:1px solid #e5e7eb;border-radius:12px;overflow:hidden;" width="100%">' +
            
            
            // Asset Name
            '<tr>' +
            
            '<td style="padding:14px 18px;background-color:#f8fafc;font-size:13px;color:#64748b;border-bottom:1px solid #e5e7eb;" width="45%">Asset Name</td>' +
            
            '<td style="padding:14px 18px;font-size:14px;font-weight:bold;color:#1f2937;border-bottom:1px solid #e5e7eb;">' +
            
            asset.Name +
            
            '</td>' +
            
            '</tr>' +
            
            
            // Asset Tag
            '<tr>' +
            
            '<td style="padding:14px 18px;background-color:#f8fafc;font-size:13px;color:#64748b;border-bottom:1px solid #e5e7eb;">Asset Tag</td>' +
            
            '<td style="padding:14px 18px;font-size:14px;font-weight:bold;color:#1f2937;border-bottom:1px solid #e5e7eb;">' +
            
            assetTag +
            
            '</td>' +
            
            '</tr>' +
            
            
            // Category
            '<tr>' +
            
            '<td style="padding:14px 18px;background-color:#f8fafc;font-size:13px;color:#64748b;border-bottom:1px solid #e5e7eb;">Category</td>' +
            
            '<td style="padding:14px 18px;font-size:14px;color:#1f2937;border-bottom:1px solid #e5e7eb;">' +
            
            assetTag +
            
            '</td>' +
            
            '</tr>' +
            
            
            // Serial Number
            '<tr>' +
            
            '<td style="padding:14px 18px;background-color:#f8fafc;font-size:13px;color:#64748b;border-bottom:1px solid #e5e7eb;">Serial Number</td>' +
            
            '<td style="padding:14px 18px;font-size:14px;color:#1f2937;border-bottom:1px solid #e5e7eb;">' +
            
            serialNumber +
            
            '</td>' +
            
            '</tr>' +
            
            
            // Condition
            '<tr>' +
            
            '<td style="padding:14px 18px;background-color:#f8fafc;font-size:13px;color:#64748b;border-bottom:1px solid #e5e7eb;">Condition</td>' +
            
            '<td style="padding:14px 18px;font-size:14px;color:#1f2937;border-bottom:1px solid #e5e7eb;">' +
            
            condition +
            
            '</td>' +
            
            '</tr>' +
            
            
            // Assigned Date
            '<tr>' +
            
            '<td style="padding:14px 18px;background-color:#f8fafc;font-size:13px;color:#64748b;">Assigned Date</td>' +
            
            '<td style="padding:14px 18px;font-size:14px;font-weight:bold;color:#1f2937;">' +
            
            assignedDate +
            
            '</td>' +
            
            '</tr>' +
            
            '</table>' +
            
            '</td>' +
            
            '</tr>' +
            
            
            // IMPORTANT
            '<tr>' +
            
            '<td style="padding:25px 35px 10px 35px;">' +
            
            '<table border="0" cellpadding="0" cellspacing="0" style="background-color:#fff8e8;border:1px solid #f8df9f;border-radius:12px;" width="100%">' +
            
            '<tr>' +
            
            '<td style="padding:18px 20px;">' +
            
            '<div style="font-size:14px;font-weight:bold;color:#8a5a00;">Important</div>' +
            
            '<div style="font-size:13px;line-height:21px;color:#73510b;margin-top:6px;">' +
            
            getAction(alertType) +
            
            '</div>' +
            
            '</td>' +
            
            '</tr>' +
            
            '</table>' +
            
            '</td>' +
            
            '</tr>' +
            
            
            // FOOTER
            '<tr>' +
            
            '<td style="padding:25px 35px 30px 35px;">' +
            
            '<div style="font-size:14px;line-height:22px;color:#64748b;">If you have any questions regarding this warranty, please contact your HR or IT administrator.</div>' +
            
            '<div style="font-size:14px;color:#1f2937;margin-top:20px;">Regards,</div>' +
            
            '<div style="font-size:14px;font-weight:bold;color:#182b49;margin-top:4px;">MyCoda Smart Portal</div>' +
            
            '</td>' +
            
            '</tr>' +
            
            
            // BOTTOM
            '<tr>' +
            
            '<td style="background-color:#f8fafc;padding:20px 35px;border-top:1px solid #e5e7eb;">' +
            
            '<div style="font-size:11px;line-height:18px;color:#94a3b8;text-align:center;">' +
            
            'This is an automated notification from MyCoda Smart Portal.<br />' +
            
            'Please do not reply directly to this email.' +
            
            '</div>' +
            
            '</td>' +
            
            '</tr>' +
            
            
            '</table>' +
            
            '</td>' +
            
            '</tr>' +
            
            '</table>' +
            
            '</body>' +
            
            '</html>';
    }
}