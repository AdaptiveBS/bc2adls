page 82579 "AJE B2A Fields"
{
    APIPublisher = 'bc2adlsTeamMicrosoft';
    APIGroup = 'bc2adls';
    APIVersion = 'v1.2';
    ApplicationArea = All;
    Caption = 'ajeB2AFields';
    DeleteAllowed = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    EntityName = 'ajeAdlseField';
    EntitySetName = 'ajeAdlseFields';
    PageType = API;
    SourceTable = "Field";
    SourceTableView = where(Enabled = const(true), Class = const(Normal), ObsoleteState = filter(<> Removed));

    layout
    {
        area(Content)
        {
            repeater(General)
            {
                field(no; Rec."No.")
                {
                    Caption = 'No.';
                }
                field(name; name)
                {
                    Caption = 'name';
                }
                field(dataFormat; DataFormat)
                {
                    Caption = 'dataFormat';
                }
                field(displayName; Rec.FieldName)
                {
                    Caption = 'displayName';
                }
                field(maximumLength; Rec.Len)
                {
                    Caption = 'maximumLength';
                }
                field(enabledADLSE; ADLSEEnabled)
                {
                    Caption = 'Enabled ADLSE';
                }
            }
        }
    }
    var
        ADLSEFieldRecordRef: RecordRef;
        TableIDFieldRef: FieldRef;
        FieldIDFieldRef: FieldRef;
        EnabledFieldRef: FieldRef;
        name: Text;
        DataFormat: Text;
        AppliedTraits: JsonArray;
        ADLSEEnabled: Boolean;

    trigger OnAfterGetRecord()
    var
        ADLSECDMUtil: Codeunit "ADLSE CDM Util";
        ADLSEUtil: Codeunit "ADLSE Util";
        RecordRef: RecordRef;
        FieldRef: FieldRef;

    begin
        RecordRef.Open(Rec.TableNo);
        FieldRef := RecordRef.Field(Rec."No.");
        ADLSECDMUtil.GetCDMAttributeDetails(FieldRef.Type(), DataFormat, AppliedTraits);
        name := ADLSEUtil.GetDataLakeCompliantFieldName(FieldRef);
        RecordRef.Close();

        TableIDFieldRef.SetRange(Rec.TableNo);
        FieldIDFieldRef.SetRange(Rec."No.");
        ADLSEEnabled := ADLSEFieldRecordRef.FindFirst();
    end;

    trigger OnOpenPage()
    begin
        ADLSEFieldRecordRef.Open(82562);
        TableIDFieldRef := ADLSEFieldRecordRef.Field(1);
        FieldIDFieldRef := ADLSEFieldRecordRef.Field(2);
        EnabledFieldRef := ADLSEFieldRecordRef.Field(3);
        EnabledFieldRef.SetRange(true);
    end;
}
