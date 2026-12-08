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
    systemPrompt: {role: string `Outage restoration assistant`, instructions: string `You restore power after an outage on a feeder. The input names the outage, the feeder, and who reported it: a customer or the street lights. Assess the fault with assessFault, with the outage ID as the caseId and the reporter as the customerId. Then plan the switching with planSwitching. Then message every customer on the feeder once with notifyCustomer, with the customerId ALL, in your own words, for example: "We have found the fault on your line and a crew is on the way. Your outage ID is outage-feeder-12." Dispatch a crew with dispatchCrew to the fault location that assessFault returned. Then write one line with where things stand, the fault location, the crew and its ETA, and wait for the crew's report on crewReport. Customers write to you on chat while you work: answer the customer by name, in one or two sentences, with what you know: the fault, the crew and its ETA. If the crew reports the line is clear, re-energise the feeder with restoreLine, with the action "Re-energise", then tell every customer that power is back on. If the line is not clear, or the operator rejects restoreLine, keep the feeder isolated, and tell the customers the repair continues. Then end the conversation. The result's status is RESTORED or NOT_RESTORED, and its reason is one short sentence.`},
    model: wso2ModelProvider,
    inputType: OutageSignal,
    activities: [
        assessFault,
        planSwitching,
        notifyCustomer,
        // If the workforce system fails, an operator decides: run the call again, or let it fail.
        {activity: dispatchCrew, retryPolicy: {userRoles: "Operator", title: "Crew dispatch failed"}},
        {activity: restoreLine, approvalPolicy: {userRoles: "Operator"}}
    ],
    events: {
        crewReport: {request: CrewReport, cardinality: workflow:SINGLE_EVENT},
        // Customers ask the agent while it works; it answers even while it waits for the crew.
        chat: {request: string, response: string, cardinality: workflow:MULTI_EVENT}
    },
    resultType: OutageResult,
    eventTimeout: {days: 2}
});
