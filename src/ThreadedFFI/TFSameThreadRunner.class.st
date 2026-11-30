"
I run the callouts in the same thread of the VM.
This runner blocks the current execution of the VM to run the callout.
"
Class {
	#name : 'TFSameThreadRunner',
	#superclass : 'TFRunner',
	#classInstVars : [
		'uniqueInstance'
	],
	#category : 'ThreadedFFI-Worker',
	#package : 'ThreadedFFI',
	#tag : 'Worker'
}

{ #category : 'accessing' }
TFSameThreadRunner class >> runnerName [

	^ 'VM Thread'
]

{ #category : 'accessing' }
TFSameThreadRunner class >> uniqueInstance [

	^ uniqueInstance ifNil: [ uniqueInstance := self new ]
]

{ #category : 'executing' }
TFSameThreadRunner >> doInitialize [

	super doInitialize.
	handle := self primitiveGetRunnerAddress.
	self applyThreadName
]

{ #category : 'initialization' }
TFSameThreadRunner >> initialize [ 

	name := self class runnerName.
	super initialize
]

{ #category : 'executing' }
TFSameThreadRunner >> invokeFunction: function withArguments: aCollection [

	function validate.
	^ self primitivePerformWorkerCall: function withArguments: aCollection
]

{ #category : 'private' }
TFSameThreadRunner >> primitiveGetRunnerAddress [

	<primitive: 'primitiveGetSameThreadRunnerAddress'>

	self primitiveFailed
]

{ #category : 'private' }
TFSameThreadRunner >> primitivePerformWorkerCall: aTFExternalFunction withArguments: argumentHolder [

	<primitive: 'primitiveSameThreadCallout' error: ec>

	self primitiveFailed
]

{ #category : 'private' }
TFSameThreadRunner >> primitivePerformWorkerCall: aTFExternalFunction
		withArguments: argumentHolder
		withReturnHolder: aReturnHolder
		usingSemaphore: anInteger [

	^ self shouldNotImplement
]

{ #category : 'private' }
TFSameThreadRunner >> setNameTo: aProcess [

	aProcess name: 'VM Thread Direct Callback'
]
