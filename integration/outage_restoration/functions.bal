// Copyright (c) 2026, Choreo Labs LLC. (https://choreolabs.com).
//
// Choreo Labs licenses this file to you under the Apache License,
// Version 2.0 (the "License"); you may not use this file except
// in compliance with the License.
// You may obtain a copy of the License at
//
//   http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing,
// software distributed under the License is distributed on an
// "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
// KIND, either express or implied.  See the License for the
// specific language governing permissions and limitations
// under the License.


import ballerina/workflow;

@workflow:Activity
function assessFault(string caseId, string customerId) returns FaultAssessment|error {
    FaultAssessment assessment = check gridClient->post("/oms/assess", {caseId, customerId});
    return assessment;
}

@workflow:Activity
function planSwitching(string caseId, string feederId) returns SwitchingPlan|error {
    SwitchingPlan plan = check gridClient->post("/scada/switching-plan", {caseId, feederId});
    return plan;
}

@workflow:Activity
function notifyCustomer(string caseId, string customerId, string message) returns error? {
    json _ = check gridClient->post("/crm/notify", {caseId, customerId, message});
}

@workflow:Activity
function dispatchCrew(string caseId, string feederId, string faultLocation) returns CrewDispatch|error {
    CrewDispatch dispatch = check gridClient->post("/wfm/dispatch", {caseId, feederId, faultLocation});
    return dispatch;
}

@workflow:Activity
function restoreLine(string caseId, string feederId, string action) returns error? {
    json _ = check gridClient->post("/scada/restore", {caseId, feederId, action});
}
