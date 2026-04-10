# Enterprise Edition CPQ Express

Enterprise Edition CPQ Express is a high-performance, Salesforce-native Configure, Price, Quote (CPQ) solution designed for speed, flexibility, and a premium user experience. It leverages a modern **CSD (Controller-Service-DAO)** architecture to provide a seamless quoting experience with Excel-like efficiency.

---

## 🏗️ Technical Architecture & Stack

- **Frontend**: Lightning Web Components (LWC) with a focus on reactive design and performance.
- **Backend**: Apex following the **Controller-Service-DAO** pattern:
    - **Controller**: Manages LWC interaction and input validation.
    - **Service**: Orchestrates business logic, pricing calculations, and PDF generation.
    - **DAO (Data Access Object)**: Encapsulates SOQL queries, ensuring separation of concerns.
    - **BaseDAO**: A unified utility for secure DML operations.
- **Storage**: Custom Salesforce Objects and ContentVersion for document management.

---

## 📊 Data Model & Relationships

The application is built on a robust relational structure:

![Data Model Diagram](images/data_model.png)

- **Quote (`Quote__c`)**: The primary container for a pricing proposal.
- **Quote Line Items (`QuoteLineItem__c`)**: Individual line records representing Resources, Products, or Add-ons.
- **Resource Role (`Resource_Role__c`)**: Master data for labor resources (e.g., Consultant, Architect).
- **Inventory (`Inventory__c`)**: Master data for non-labor items (Products and Add-Ons).
- **Quote Approval History (`QuoteApprovalHistory__c`)**: Audit trail for the approval lifecycle.

---

## 🔄 Project Flow

1.  **Identify**: Select an Account and create a new **Quote**.
2.  **Configure**: Use the **Quote Workbench** to add Line Items using the high-speed **Quick Add** interface.
3.  **Refine**: Assign items to **Project Phases**, adjust quantities, durations, and manage billing units (Hours, Months, etc.).
4.  **Calculate**: Real-time margin and total calculations ensure profitability and accuracy.
5.  **Propose**: Generate a professional **PDF Proposal** directly from the workbench and send to associated contacts or external email.
6.  **Review**: Submit for approval; once approved, the quote enters a **Read-Only** state to ensure data integrity.
7.  **Dispatch**: Send the generated PDF directly to the customer via the integrated **Email Client**.

---

## ✨ Premium Features

### 1. ⚡ Quick Add (Excel-like feel)
The **Quick Add** row allows users to rapidly insert Resources, Products, and Add-ons using keyboard-centric navigation. This feature eliminates "click-fatigue" and brings the speed of a spreadsheet directly into Salesforce.

### 2. 📅 Easy Phase Allocation
Organize complex project deliveries by allocating line items to specific **Phases**. This allows for segmented pricing and clearer project breakdowns for the end customer.

### 3. 📧 Direct PDF Sending & Manual Dispatch
Generate professional Quote PDFs and email them instantly. The system supports:
- Automated recipient selection from Account Contacts.
- **Manual Email Entry** for ad-hoc recipients.
- Full email history tracking.

### 4. ⚙️ Smart Configuration (Product as Service)
The **Admin Settings** dashboard provides granular control over the CPQ environment:
- Toggle visibility of Resources, Products, and Add-ons.
- **Product as Service**: Enable a specialized mode that treats physical products as recurring services, complete with duration and billing interval logic.

---

## 🛠️ Getting Started

1.  Assign the **CPQ Manager** or **CPQ User** Permission Set to your users.
2.  Navigate to the **Express CPQ** App from the App Launcher.
3.  Ensure your **Resource Roles** and **Inventory** items are populated with rates and costs.
