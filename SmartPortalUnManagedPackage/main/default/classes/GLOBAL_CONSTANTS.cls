/**
 * @description Global constants for the application
 * @createdDate - 11/08/2026
 * @createdBy - abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
public with sharing class GLOBAL_CONSTANTS {
    
    
    // =========================
    // Contacts Messages
    // =========================
    
    /*     USED IN CONTACTS TRIGGER HANDLER      */
    public static final String contacts_ERROR_DUPLICATE_EMAIL_IN_INSERT = 'Duplicate email address found among the records being inserted.';
    public static final String contacts_ERROR_EMAIL_ALREADY_REGISTERED = 'This email address is already registered. Please use a different email address.';
    
    
    // =========================
    // Projects Messages
    // =========================
    
    /*     USED IN PROJECTS TRIGGER HANDLER      */
    public static final String projects_ERROR_HAS_APPROVED_TIMESHEETS = 'This project cannot be deleted because it has one or more approved timesheets.';
    
    
    
    // =========================
    // Project Assignments Messages
    // =========================
    
    /*     USED IN PROJECT ASSIGNMENTS TRIGGER HANDLER      */
    public static final String projectAssignments_ERROR_HAS_APPROVED_TIMESHEETS = 'This project assignment cannot be deleted because it has one or more approved timesheets.';
    public static final String projectAssignments_ERROR_EXCEEDS_MAX_WORKING_HOURS = 'An employee\'s total assigned working hours cannot exceed 45 hours per week. Please reduce the hours already assigned to this employee before assigning this project.';
    
    
    
    // =========================
    // Timesheet Messages
    // =========================
    
    /*    USED IN TIMESHEETS TRIGGER HANDLER      */
    public static final String timesheets_ERROR_APPROVED_TIMESHEET_DELETE = 'Approved timesheets cannot be deleted.';
    public static final String timesheets_ERROR_APPROVED_TIMESHEET_UPDATE = 'Approved timesheets cannot be updated.';
    public static final String timesheets_ERROR_TIMESHEET_UNASSIGNED_WEEK = 'Timesheets for unassigned weeks cannot be created.';
    public static final String timesheets_ERROR_TIMESHEET_DUPLICATE = 'Timesheet for this week already exists.';
    
    
    
    // =========================
    // Timesheet Entries Messages
    // =========================
    
    /*     USED IN TIMESHEET ENTRIES TRIGGER HANDLER      */
    public static final String timesheetEntries_ERROR_BELONGS_TO_APPROVED_TIMESHEETS = 'You cannot delete entries from an approved timesheet.';
    public static final String timesheetEntries_ERROR_EXCEEDS_MAX_HOURS_ALLOWED = 'Total working hours for the employee exceed 9 hours on ';
    public static final String timesheetEntries_ERROR_EXCEEDS_MAX_BREAK_ALLOWED = 'Total break time for the employee exceed 60 minutes on ';////////////added this
    public static final String timesheetEntries_ERROR_WEEKLY_HOURS_EXCEEDED = 'Total working hours cannot exceed the allowed weekly hours for this timesheet.';
    public static final String timesheetEntries_ERROR_DUPLICATE_ENTRY = 'A timesheet entry already exists for this date on this timesheet.';
    public static final String timesheetEntries_ERROR_CONFIG_NOT_FOUND = 'Timesheet configuration is not defined for the parent project.';
    public static final String timesheetEntries_ERROR_WEEKEND_ENTRY_NOT_ALLOWED = 'Weekend entries are not allowed for this project.';
    
    
    // =========================
    // EmployeeDocumentUploadAPI Class Messages
    // =========================
    
    /*     USED IN EmployeeDocumentUploadAPI REST API Class      */
    public static final Integer docUpload_HTTP_SUCCESS = 200;
    public static final Integer docUpload_HTTP_BAD_REQUEST = 400;
    public static final Integer docUpload_MAX_BASE64_LENGTH = 1500000; // 1.5 MB
    public static final String docUpload_msg_DEFAULT_DOCUMENT_TITLE = 'Untitled Document';
    public static final String docUpload_msg_DOCUMENT_UPLOADED_SUCCESSFULLY = 'The document was uploaded successfully.';
    public static final String docUpload_msg_REQUEST_BODY_EMPTY = 'The request body cannot be empty.';
    public static final String docUpload_msg_INVALID_REQUEST_FORMAT = 'The request format is invalid. Please provide a valid request.';
    public static final String docUpload_msg_DOCUMENT_SIZE_TOO_LARGE = 'The document is too large. Please upload a document smaller than 1 MB.';
    public static final String docUpload_msg_INVALID_BASE64_DOCUMENT = 'The document data is invalid. Please provide a valid Base64-encoded document.';
    public static final String docUpload_msg_DOCUMENT_BASE64_REQUIRED = 'The document data is required. Please provide the document in Base64 format.';
    public static final String docUpload_msg_DOCUMENT_NOT_PDF = 'The document must be in PDF format.';
    public static final String docUpload_msg_CONTENT_VERSION_NOT_FOUND = 'The uploaded document could not be found.';
    public static final String docUpload_msg_DOCUMENT_UPLOAD_FAILED = 'The document could not be uploaded. Please try again.';
    public static final String docUpload_msg_EMPLOYEE_NOT_FOUND = 'The specified employee could not be found.';
    public static final String docUpload_msg_EMPLOYEE_ID_REQUIRED = 'The employee ID is required.';
    public static final String docUpload_msg_DOCUMENT_VIEW_LINK_GENERATED_SUCCESSFULLY = 'The document view link was generated successfully.';
    
    
    // =========================
    // Moved From GlobalConstants deleted Class
    // =========================
    
    
    
    //Callout Constants
    public static final String POST_METHOD = 'POST';
    public static final String GET_METHOD = 'GET';
    public static final String GRANT_TYPE = 'grant_type=';
    public static final String CLIENT_ID = '&client_id=';
    public static final String CLIENT_SECRET = '&client_secret=';
    public static final String ACCESS_TOKEN = 'access_token';
    public static final String CALLOUT_UTILITY = 'CalloutUtility';
    public static final String ACCESS_TOKEN_METHOD = 'getAccessToken';
    public static final String GET_SOBJECT_RECORDS = 'getSObjectRecords';
    public static final String PROCESSED = 'processed';
    public static final String ERRORED = 'errored';
    
    //Integration Log Constants
    public static final String INTEGRATION_HANDLER = 'BaseIntegrationLogHandler';
    public Static final String METHOD_NAME_UPSERT_INTEGRATION_LOG_RECORD = 'upsertIntegrationLogs';
    
    //Platform Event related Constants
    public static final String GENERIC_PLATFORM_EVENT_PUBLISHER = 'GenericPlatformEventPublishHelper';
    public static final String PUBLISH_INTEGRATION_LOG_EVENT = 'publishIntegrationLogEvent';
    public static final String PUBLISH_ERROR_LOG_EVENT = 'publishErrorLogEvent';
    public static final String INTEGRATION_EVENT_HANDLER = 'IntegrationLogEventHandler';
    public Static final String INSERT_INTEGRATION_LOG = 'insertIntegrationLog';
    
    //Error Log Constants
    public static final String ERROR_HANDLER = 'BaseErrorLogHandler';
    public Static final String METHOD_NAME_INSERT_ERROR_LOG_RECORD = 'insertErrorLogs';
    public Static final String METHOD_NAME_INSERT_ERROR_LOG = 'insertErrorLog';
    
    //Qualified API Name for getting sandbox to Production callout details
    public Static final String SANDBOX_PRODUCTION_INTEGRATION = 'Sandbox_Production_Integration';
    
    //RecordType Name, Subject and Domain Name of the Contact which is as a Employee for the Salary Generation
    public Static final String EMPLOYEE_RECORD_TYPE = 'Employee';
    public Static final String LEAVE_REQUEST = 'Leave Request - ';
    public Static final String DOMAIN_NAME = '@codmsoftware.co.uk';
    public Static final String SALARY_INFO = 'Salary_Info';
    public Static final String APPROVED = 'Approved';
    public Static final String[] BELOW_TWENTY = new String[]{ '', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten',
    'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen' };
    public Static final String[] TENS = new String[]{ '', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety' };
    public Static final String ONLY = ' Only';
    public Static final String ZERO = 'Zero';
    public Static final String THOUSAND = ' Thousand ';
    public Static final String HUNDRED = ' Hundred ';
    public Static final String MONTHLY_SALARY_BATCH = 'GenerateMonthlySalaryBatch';
    public Static final String EXECUTE = 'execute';
    public Static final String DATE_PATTERN = '(\\d{1,2})[-/](\\d{1,2})[-/](\\d{4})';
    public Static final String INBOUND_EMAIL = 'InboundEmailService';
    public Static final String HANDLE_INBOUND_EMAIL = 'handleInboundEmail';
    public Static final String TODAY = 'today';
    public Static final String TOMORROW = 'tomorrow';
}