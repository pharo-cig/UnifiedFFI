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

{ #category : 'accessing' }
TFSameThreadRunner >> effectiveCallbackRunnerFor: aDispatchRunner [
	"Use the GIL dispatcher for image-side bookkeeping, not native registration."

	^ (aDispatchRunner isGILWorker and: [ aDispatchRunner isInGILWorkerContext ])
		  ifTrue: [ aDispatchRunner ]
		  ifFalse: [ self ]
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

{ #category : 'executing' }
TFSameThreadRunner >> returnCallback: aCallbackInvocation [
	"Complete image bookkeeping before the native same-thread exit."

	aCallbackInvocation isNull ifTrue: [ ^ self ].
	self withCallbackStackLockDo: [
		self callbackInvocationStack
			remove: aCallbackInvocation
			ifAbsent: [ ^ self cannotReturnCallbackFromOldSession: aCallbackInvocation ] ].
	[ aCallbackInvocation returnExecution ]
		whileFalse: [ self waitForCallbackReturnOrderingOn: aCallbackInvocation ]
]

{ #category : 'private' }
TFSameThreadRunner >> setNameTo: aProcess [

	aProcess name: 'VM Thread Direct Callback'
]

{ #category : 'private' }
TFSameThreadRunner >> waitForCallbackReturnOrderingOn: aCallbackInvocation [
	| semaphore semaphoreIndex |

	semaphore := Semaphore new.
	semaphoreIndex := Smalltalk registerExternalObject: semaphore.
	[
		(aCallbackInvocation prepareReturnWait: semaphoreIndex)
			ifTrue: [ semaphore wait ]
	] ensure: [
		aCallbackInvocation cancelReturnWait: semaphoreIndex.
		Smalltalk unregisterExternalObject: semaphore ]
]
