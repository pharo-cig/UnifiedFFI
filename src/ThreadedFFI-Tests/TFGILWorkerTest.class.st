Class {
	#name : 'TFGILWorkerTest',
	#superclass : 'TestCase',
	#category : 'ThreadedFFI-Tests',
	#package : 'ThreadedFFI-Tests'
}

{ #category : 'accessing' }
TFGILWorkerTest >> libraryPath [

	OSPlatform current isUnix ifTrue: [ ^ 'libTestLibrary.so' ].
	OSPlatform current isMacOS ifTrue: [ ^ 'libTestLibrary.dylib' ].
	OSPlatform current isWindows ifTrue: [ ^ 'TestLibrary.dll' ].

	self error: 'Unsupported Platform'
]

{ #category : 'running' }
TFGILWorkerTest >> runCaseManaged [

	TFFIBackend isAvailable ifFalse: [ ^ self skip ].

	super runCaseManaged
]

{ #category : 'utilities' }
TFGILWorkerTest >> singleCallbackTestFunction [

	^ TFExternalFunction
		name: 'singleCallToCallback'
		moduleName: self libraryPath
		definition: (TFFunctionDefinition
			parameterTypes: { TFBasicType pointer. TFBasicType sint32 }
			returnType: TFBasicType sint32)
]

{ #category : 'tests' }
TFGILWorkerTest >> testCallbackExecutesInsideGILWorkerContext [

	| callback function returnValue ranInGILContext worker |
	worker := TFGILWorker default.
	ranInGILContext := false.

	callback := (TFCallback
		forCallback: [ :value |
			ranInGILContext := worker isInGILWorkerContext.
			value + 1 ]
		parameters: { TFBasicType sint32 }
		returnType: TFBasicType sint32
		runner: worker)
			runStrategy: worker callbackRunningStrategy;
			yourself.

	function := TFExternalFunction
		name: 'singleCallToCallback'
		moduleName: self libraryPath
		definition: (TFFunctionDefinition
			parameterTypes: { TFBasicType pointer. TFBasicType sint32 }
			returnType: TFBasicType sint32).

	returnValue := worker invokeFunction: function withArguments: { callback getHandle. 3 }.

	self assert: returnValue equals: 5.
	self assert: ranInGILContext
]

{ #category : 'tests' }
TFGILWorkerTest >> testDeferEvaluatesBlockAndReturnsValue [

	self assert: (TFGILWorker default defer: [ 40 + 2 ]) equals: 42
]

{ #category : 'tests' }
TFGILWorkerTest >> testNestedSameThreadCallbacksInsideGILWorkerContext [
	| same worker inner outer function result mainRunner |

	same := TFSameThreadRunner uniqueInstance.
	worker := TFGILWorker default.
	function := self singleCallbackTestFunction.
	inner := TFCallback
		forCallback: [ :value | value + 1 ]
		parameters: { TFBasicType sint32 }
		returnType: TFBasicType sint32
		runner: same.
	outer := TFCallback
		forCallback: [ :value |
			same invokeFunction: function withArguments: { inner getHandle. value } ]
		parameters: { TFBasicType sint32 }
		returnType: TFBasicType sint32
		runner: same.
	worker ensureDirectCallbackProcessRegistered.
	[
		result := worker defer: [
			same invokeFunction: function withArguments: { outer getHandle. 3 } ]
	] ensure: [
		mainRunner := Smalltalk at: #gMainThreadRunner ifAbsent: [ nil ].
		mainRunner ifNotNil: [
			mainRunner isGILWorker ifTrue: [ mainRunner ensureDirectCallbackProcessRegistered ] ] ].
	self assert: result equals: 6.
	self assert: worker callbackInvocationStack isEmpty.
	self assert: same callbackInvocationStack isEmpty
]

{ #category : 'tests' }
TFGILWorkerTest >> testRepeatedSameThreadCallbacksInsideGILWorkerContext [
	| same worker callback function results ranInGIL mainRunner |

	same := TFSameThreadRunner uniqueInstance.
	worker := TFGILWorker default.
	ranInGIL := true.
	callback := TFCallback
		forCallback: [ :value |
			ranInGIL := ranInGIL and: [ worker isInGILWorkerContext ].
			value + 1 ]
		parameters: { TFBasicType sint32 }
		returnType: TFBasicType sint32
		runner: same.
	function := TFExternalFunction
		name: 'singleCallToCallback'
		moduleName: self libraryPath
		definition: (TFFunctionDefinition
			parameterTypes: { TFBasicType pointer. TFBasicType sint32 }
			returnType: TFBasicType sint32).
	worker ensureDirectCallbackProcessRegistered.
	[
		results := worker defer: [
			(1 to: 25) collect: [ :value |
				same invokeFunction: function withArguments: { callback getHandle. value } ] ]
	] ensure: [
		mainRunner := Smalltalk at: #gMainThreadRunner ifAbsent: [ nil ].
		mainRunner ifNotNil: [
			mainRunner isGILWorker ifTrue: [ mainRunner ensureDirectCallbackProcessRegistered ] ] ].
	self assert: results equals: ((1 to: 25) collect: [ :value | value + 2 ]).
	self assert: ranInGIL.
	self assert: callback runner identicalTo: same.
	self assert: worker callbackInvocationStack isEmpty.
	self assert: same callbackInvocationStack isEmpty
]

{ #category : 'tests' }
TFGILWorkerTest >> testRepeatedSameThreadCallbacksOutsideGILWorkerContext [
	| same callback function results |

	same := TFSameThreadRunner uniqueInstance.
	callback := TFCallback
		forCallback: [ :value | value + 1 ]
		parameters: { TFBasicType sint32 }
		returnType: TFBasicType sint32
		runner: same.
	function := TFExternalFunction
		name: 'singleCallToCallback'
		moduleName: self libraryPath
		definition: (TFFunctionDefinition
			parameterTypes: { TFBasicType pointer. TFBasicType sint32 }
			returnType: TFBasicType sint32).
	results := (1 to: 25) collect: [ :value |
		same invokeFunction: function withArguments: { callback getHandle. value } ].
	self assert: results equals: ((1 to: 25) collect: [ :value | value + 2 ]).
	self assert: same callbackInvocationStack isEmpty
]

{ #category : 'tests' }
TFGILWorkerTest >> testSameThreadCallbackSurvivesGCInsideGILWorkerContext [
	| same worker callback function results callbackCount mainRunner |

	same := TFSameThreadRunner uniqueInstance.
	worker := TFGILWorker default.
	function := self singleCallbackTestFunction.
	callbackCount := 0.
	callback := TFCallback
		forCallback: [ :value |
			callbackCount := callbackCount + 1.
			Smalltalk garbageCollect.
			value + 1 ]
		parameters: { TFBasicType sint32 }
		returnType: TFBasicType sint32
		runner: same.
	worker ensureDirectCallbackProcessRegistered.
	[
		results := worker defer: [
			(1 to: 5) collect: [ :value |
				same invokeFunction: function withArguments: { callback getHandle. value } ] ]
	] ensure: [
		mainRunner := Smalltalk at: #gMainThreadRunner ifAbsent: [ nil ].
		mainRunner ifNotNil: [
			mainRunner isGILWorker ifTrue: [ mainRunner ensureDirectCallbackProcessRegistered ] ] ].
	self assert: callbackCount equals: 5.
	self assert: results equals: #(3 4 5 6 7).
	self assert: worker callbackInvocationStack isEmpty.
	self assert: same callbackInvocationStack isEmpty
]
