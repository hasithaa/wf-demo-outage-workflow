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


type OutageReport record {|
    string caseId;
    string customerId;
    string customerName;
    string address;
|};

type FaultAssessment record {|
    string feederId;
    string faultLocation;
    int customersAffected;
|};

type SwitchingPlan record {|
    string planId;
    string steps;
|};

type CrewDispatch record {|
    string crewId;
    string eta;
|};

type CrewReport record {|
    string crewId;
    boolean lineClear;
    string notes;
|};

type OutageResult record {|
    "RESTORED"|"NOT_RESTORED" status;
    string reason;
|};

type OutageSignal record {|
    string outageId;
    string feederId;
    string channel;
    string reportedBy;
    string location;
|};

type StreetLightFault record {|
    string lightId;
    string feederId;
    string errorCode;
    string location;
|};

type FeederLookup record {|
    string feederId;
|};

type ChatMessage record {|
    string customerName;
    string text;
|};

type OutageStart record {|
    string outageId;
    boolean joined;
    string? reply;
|};
