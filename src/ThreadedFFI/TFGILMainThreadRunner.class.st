"
I represent the launcher-provided GIL worker that is bound to the process main thread.
It is only available when the VM was started with --gil-worker.
"
Class {
	#name : 'TFGILMainThreadRunner',
	#superclass : 'TFMainThreadRunner',
	#traits : 'TFTGILWorker',
	#classTraits : 'TFTGILWorker classTrait',
	#category : 'ThreadedFFI-Worker',
	#package : 'ThreadedFFI',
	#tag : 'Worker'
}

{ #category : 'accessing' }
TFGILMainThreadRunner class >> default [

	^ self uniqueInstance
]

{ #category : 'testing' }
TFGILMainThreadRunner class >> isAvailable [

	<primitive: 'primitiveHasMainThreadGILWorker' error: ec>

	^ false
]

{ #category : 'accessing' }
TFGILMainThreadRunner class >> runnerName [

	^ 'Main Thread (GIL)'
]

{ #category : 'accessing' }
TFGILMainThreadRunner class >> uniqueInstance [

	self isAvailable 
		ifFalse: [ self error: 'Main-thread GIL worker requires the VM to be started with --gil-worker' ].
	
	^ super uniqueInstance
]

{ #category : 'private' }
TFGILMainThreadRunner >> primitiveCreateWorker [

	^ self
]

{ #category : 'private' }
TFGILMainThreadRunner >> returnCallback: aCallbackInvocation [
	"Native entry order, not green-process completion order, determines return."
	| isDirect |
	
	aCallbackInvocation isNull ifTrue: [ ^ self ].
	
	isDirect := aCallbackInvocation isDirectTransport.
	self withCallbackStackLockDo: [
		self callbackInvocationStack
			remove: aCallbackInvocation
			ifAbsent: [ ^ self cannotReturnCallbackFromOldSession: aCallbackInvocation ] ].
			
	[ aCallbackInvocation returnExecution ]
		whileFalse: [ self waitForCallbackReturnOrderingOn: aCallbackInvocation ].
	
	isDirect ifTrue: [
		self error: 'Direct GIL callback return unexpectedly resumed after primitiveCallbackReturn' ]
]

{ #category : 'private' }
TFGILMainThreadRunner >> workerAddress [

	^ (ExternalAddress loadSymbol: 'mainThreadGILWorker') pointerAt: 1
]
