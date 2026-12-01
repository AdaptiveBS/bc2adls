page 82578 "AJE B2A Tables"
{
    APIPublisher = 'bc2adlsTeamMicrosoft';
    APIGroup = 'bc2adls';
    APIVersion = 'v1.2';
    ApplicationArea = All;
    Caption = 'ajeB2ATables';
    DeleteAllowed = false;
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    EntityName = 'ajeAdlseTable';
    EntitySetName = 'ajeAdlseTables';
    ODataKeyFields = SystemId;
    PageType = API;
    //SourceTable = AllObjWithCaption;
    //SourceTableView = where("Object Type" = const(Table));
    SourceTable = "Table Metadata";
    SourceTableView = where(TableType = const(Normal));

    layout
    {
        area(Content)
        {
            repeater(General)
            {
                Caption = 'definitions';
                field(systemId; Rec.SystemId)
                {
                    Caption = 'SystemId';
                }
                field(objectID; Rec.ID)
                {
                    Caption = 'Object ID';
                }
                field(entityName; ADLSEUtil.GetDataLakeCompliantTableName(Rec.ID))
                {
                    Caption = 'Entity Name';
                }
                field(displayName; ADLSEUtil.GetTableName(Rec.ID))
                {
                    Caption = 'Display Name';
                }
                field(description; StrSubstNo(RepresentsTableTxt, ADLSEUtil.GetTableName(Rec.ID)))
                {
                    Caption = 'Description';
                }
                field(enabledADLSE; ADLSEEnabled)
                {
                    Caption = 'Enabled ADLSE';
                }
                field(primaryKey; primaryKey)
                {
                    Caption = 'Primary Key';
                }
            }
            part(fields; "AJE B2A Fields")
            {
                Caption = 'hasAttributes';
                EntityName = 'ajeAdlseField';
                EntitySetName = 'ajeAdlseFields';
                SubPageLink = TableNo = field(ID);
            }
        }
    }
    var
        ADLSEExecution: Codeunit "ADLSE Execution";
        ADLSEUtil: Codeunit "ADLSE Util";
        ADLSETableRecordRef: RecordRef;
        TableIDFieldRef: FieldRef;
        EnabledFieldRef: FieldRef;
        ADLSEEnabled: Boolean;
        primaryKey: Text;
        RepresentsTableTxt: Label 'Represents the table %1', Comment = '%1: table caption';


    trigger OnAfterGetRecord()
    var
        KeyRec: Record "Key";
    begin
        TableIDFieldRef.SetRange(Rec.ID);
        ADLSEEnabled := ADLSETableRecordRef.FindFirst();
        Clear(primaryKey);
        if KeyRec.Get(Rec.ID, 1) then
            primaryKey := KeyRec.Key;
    end;

    trigger OnOpenPage()
    var
        ExclusionIDs: List of [Integer];
        FilterString: Text;
        TableID: Integer;
    begin

        Rec.SetRange(Scope, Rec.Scope::Cloud);
        Rec.SetFilter("AL Namespace", '<>%1', 'System.Device');
        REc.FilterGroup(4);
        Rec.SetFilter(ID, '<>%1&<>%2&<>%3&<>%4&<>%5&<>%6&<>%7&<>%8&<>%9', 2000000040, 2000000082, 2000000140, 2000000141, 2000000154, 2000000222, 2000000223, 2000000235, 2000000236);
        REc.FilterGroup(0);

        if Rec.FindSet() then
            repeat
                if not TryOpenRecordRef(Rec.ID) then
                    ExclusionIDs.Add(Rec.ID);
            until Rec.Next() = 0;

        foreach TableID in ExclusionIDs do begin
            if FilterString <> '' then
                FilterString += '&';
            FilterString += '<>' + Format(TableID);
        end;

        Rec.SetFilter(ID, FilterString);
        if Rec.FindFirst() then;

        ADLSETableRecordRef.Open(82561);
        TableIDFieldRef := ADLSETableRecordRef.Field(1);
        EnabledFieldRef := ADLSETableRecordRef.Field(3);
        EnabledFieldRef.SetRange(true);
    end;

    [TryFunction]
    local procedure TryOpenRecordRef(TableID: Integer)
    var
        RRef: RecordRef;
    begin
        RRef.Open(TableID);
        RRef.Close();
    end;

    [ServiceEnabled]
    procedure ScheduleExport(var ActionContext: WebServiceActionContext)
    begin
        ADLSEExecution.ScheduleExport();
        SetActionResponse(ActionContext, Rec.SystemId);
    end;

    [ServiceEnabled]
    procedure SetOnHold(var ActionContext: WebServiceActionContext)
    begin
        ADLSEExecution.SetOnHold();
        SetActionResponse(ActionContext, Rec.SystemId);
    end;

    [ServiceEnabled]
    procedure Restart(var ActionContext: WebServiceActionContext)
    begin
        ADLSEExecution.Restart();
        SetActionResponse(ActionContext, Rec.SystemId);
    end;

    local procedure SetActionResponse(var ActionContext: WebServiceActionContext; AdlsId: Guid)
    begin
        SetActionResponse(ActionContext, Page::"AJE B2A Tables", AdlsId);
    end;

    local procedure SetActionResponse(var ActionContext: WebServiceActionContext; PageId: Integer; DocumentId: Guid)
    begin
        ActionContext.SetObjectType(ObjectType::Page);
        ActionContext.SetObjectId(PageId);
        ActionContext.AddEntityKey(Rec.FieldNo(SystemId), DocumentId);
        ActionContext.SetResultCode(WebServiceActionResultCode::Updated);
    end;
}
