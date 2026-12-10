/**
 * @description Wrapper class of UserDataApi
 * @createdDate - 08/05/2026
 * @createdBy - Aditya Rai
 * @LastModifiedDate  - 14/05/2026
 * @LastModifiedBy  - Aditya Rai
 */
global class UserDataWrapper {
    
    // ═══════════════════════════════
    // REQUEST CLASS
    // ═══════════════════════════════
    
    global class UserDataRequest {
        public String email;
    }
    // ═══════════════════════════════
    // UPLOADED DOCUMENTS CLASS
    // ═══════════════════════════════
    
    global class documentDetails {
        public String docName;
        public String docSize;
        public String docId;
    }
    global class UploadedDocuments {
        public Boolean isUploaded;
        public String docType;
        public documentDetails docObject;
    }

     //Changes made by Surjeet on 13/10/2026 for Quarterly Review
    // ═══════════════════════════════
    // QUARTERLY REVIEW CLASSES
    // ═══════════════════════════════
        global class ReviewRequest {
            public String  action;               
            public String  email;
            public List<ReviewAnswer> answers;
            // manager fields
            public String  recordId;
            public Integer managerRating;
            public String  strengths;
            public String  areasToImprove;
            public String  comments;
            public String  contactId;
        }
        global class ReviewAnswer {
            public String  questionId;
            public String  questionText;
            public String  questionType;
            public Integer rating;
            public String  reason;
            public String  text;
        }
        global class ReviewQuestion {
            public String  id;
            public String  text;
            public String  type;
            public String  section;
            public Decimal order;
        }
        global class ManagerReviewItem {
            public String  recordId;
            public String  employeeName;
            public String  role;
            public String  status;
            public List<ReviewAnswer> answers = new List<ReviewAnswer>();
            public Decimal managerRating;
            public String  strengths;
            public String  areasToImprove;
            public String  comments;
        }
        global class MyRatingItem {
            public String cycleName;
            public String cycleLabel;
            public Date periodEnd;
            public Decimal managerRating;
        }
        global class ReviewResponse {
            public Boolean success = false;
            public String  message;
            public String  status;
            public String  cycleLabel;
            public Date    lastDate;
            public String  recordId;
            public List<ReviewQuestion> questions = new List<ReviewQuestion>();
            public List<ReviewAnswer> savedAnswers = new List<ReviewAnswer>();
            public List<ManagerReviewItem> managerReviews = new List<ManagerReviewItem>();
            public List<MyRatingItem> myRatings = new List<MyRatingItem>();
        }
        //Changes made by Surjeet on 13/10/2026 for Quarterly Review

    
    // ═══════════════════════════════
    // RESPONSE CLASS
    // ═══════════════════════════════
    
    global class UserDataResponse {
        public String message;
        public String name;
        public String email;
        public String personalEmail;
        public String contactId;
        public String phone;
        public String manager;
        public String location;
        public String status;
        public Date   joiningDate;
        public String gender;
        public Date   DOB;
        public String bloodGroup;
        public String maritalStatus;
        public String nationality;
        public String projectName;
        public String permanenetAddress;
        public String currentAddress;
        public String department;
        public String employeeCode;
        public String workMode;
        public String ctc;
        public String basicSalary;
        public String hRA;
        public String dA;
        public String officeIp;
        public String designation;
        public Decimal totalLeaves;
        public Decimal leavesUsed;
        public Decimal remainingLeaves;
        public String jobType;
        public String public_Holidays_String;
        public String Reporting_Time;
        public String Account_Holder_Name;
        public String ifsc_code;
        public String Bank_Account_Number;
        public String Bank_Name;
        public String PAN;
        public String Aadhar_Number;
        public String UAN_Universal_Account_Number;
        public String role;
        public List<UploadedDocuments> uploadedDocuments = new List<UploadedDocuments>();
        
        //Changes made by Surjeet on 13/10/2026 for Quarterly Review
        public Boolean quarterlyReviewVisible = false;
        public String  quarterlyReviewStatus;
        public Date    quarterlyReviewLastDate;
        public Boolean managerReviewVisible = false;
        public Date    managerReviewLastDate;
        //Changes made by Surjeet on 13/10/2026 for Quarterly Review

        //Changes made by Surjeet on 21/10/2026
        public String profilePhotoBase64;
        public String profilePhotoType;
        //Changes made by Surjeet on 21/10/2026
    }
}