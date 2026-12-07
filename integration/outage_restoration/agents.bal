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


import ballerina/ai;
import ballerina/workflow;

final ai:Wso2ModelProvider wso2ModelProvider = check ai:getDefaultModelProvider();
final workflow:DurableAgent outageAgent = check new ({
    systemPrompt: {role: string `Outage restoration assistant`, instructions: string `You restore power after an outage. Assess the fault with assessFault, then plan the switching with planSwitching. Then send the customer one message with notifyCustomer: greet them by name, say the fault is found on their feeder and a crew is being dispatched, and give the case ID. Dispatch a crew with dispatchCrew. Then wait for the crew's report on crewReport. If the crew reports the line is clear, re-energise the feeder with restoreLine, with the action "Re-energise", then tell the customer by name that power is back on. If the line is not clear, or the operator rejects restoreLine, keep the feeder isolated, tell the customer the repair continues, and end. End with the status RESTORED or NOT_RESTORED, and a short reason.`},
    model: wso2ModelProvider,
    inputType: OutageReport,
    activities: [
        assessFault,
        planSwitching,
        notifyCustomer,
        // If the workforce system fails, an operator decides: run the call again, or let it fail.
        {activity: dispatchCrew, retryPolicy: {userRoles: "Operator", title: "Crew dispatch failed"}},
        {activity: restoreLine, approvalPolicy: {userRoles: "Operator"}}
    ],
    events: {crewReport: {request: CrewReport, cardinality: workflow:SINGLE_EVENT}},
    resultType: OutageResult,
    eventTimeout: {days: 2}
});
