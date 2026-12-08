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


import ballerina/http;
import ballerina/workflow;
import ballerina/workflow.management.rest as _;

listener http:Listener httpDefaultListener = http:getDefaultListener();

service /outages on httpDefaultListener {
    resource function post .(@http:Payload OutageReport payload) returns OutageStart|error {
        // One run per feeder: the feeder that serves the address names the outage.
        FeederLookup feeder = check gridClient->post("/oms/feeder", {address: payload.address});
        string outageId = string `outage-feeder-${feeder.feederId}`;
        OutageSignal signal = {outageId, feederId: feeder.feederId, channel: "customer", reportedBy: payload.customerName,
            location: payload.address};
        string|error started = outageAgent.runWithId(outageId, "Restore power for this outage", signal);
        if started is workflow:InstanceAlreadyExistsError {
            // Already being restored: the report joins the running agent as a chat turn.
            string message = string `${payload.customerName}: My power is out at ${payload.address}.`;
            string reply = check chat(outageId, message);
            return {outageId, joined: true, reply};
        }
        _ = check started;
        return {outageId, joined: false, reply: ()};
    }

    resource function post [string outageId]/chat(@http:Payload ChatMessage payload) returns string|error {
        return chat(outageId, string `${payload.customerName}: ${payload.text}`);
    }

    resource function post [string outageId]/crew\-report(@http:Payload CrewReport payload) returns error? {
        _ = check outageAgent.sendData(outageId, "crewReport", payload);
    }
}

// Sends a chat turn to the outage's agent and waits for its answer.
function chat(string outageId, string message) returns string|error {
    string token = check outageAgent.sendData(outageId, "chat", message);
    return outageAgent.waitForDataResult(outageId, token);
}
