"
I isolate callback dispatch and return bookkeeping in tests without entering native code or creating a worker thread.
"
Class {
	#name : 'TFTestCallbackRunner',
	#superclass : 'TFRunner',
	#instVars : [
		'gilWorker',
		'inGILContext',
		'returnedInvocation',
		'pendingCallbacks'
	],
	#category : 'ThreadedFFI-Tests',
	#package : 'ThreadedFFI-Tests'
}

{ #category : 'accessing' }
TFTestCallbackRunner >> gilWorker: aBoolean [

	gilWorker := aBoolean
]

{ #category : 'executing' }
TFTestCallbackRunner >> handleExceptionDuring: aBlock [

	^ aBlock value
]

{ #category : 'accessing' }
TFTestCallbackRunner >> inGILContext: aBoolean [

	inGILContext := aBoolean
]

{ #category : 'initialization' }
TFTestCallbackRunner >> initialize [

	super initialize.
	callbackInvocationStack := Stack new.
	stackProtect := Semaphore forMutualExclusion.
	gilWorker := false.
	inGILContext := false
]

{ #category : 'testing' }
TFTestCallbackRunner >> isGILWorker [

	^ gilWorker
]

{ #category : 'testing' }
TFTestCallbackRunner >> isInGILWorkerContext [

	^ inGILContext
]

{ #category : 'private' }
TFTestCallbackRunner >> lookupCallback: aCallback [

	^ aCallback
]

{ #category : 'private' }
TFTestCallbackRunner >> nextPendingCallback [

	(pendingCallbacks isNil or: [ pendingCallbacks isEmpty ]) ifTrue: [ ^ nil ].
	^ pendingCallbacks removeFirst
]

{ #category : 'utilities' }
TFTestCallbackRunner >> queueCallback: anInvocation [

	pendingCallbacks ifNil: [ pendingCallbacks := OrderedCollection new ].
	pendingCallbacks add: anInvocation
]

{ #category : 'utilities' }
TFTestCallbackRunner >> resetCallbacks [

	callbackInvocationStack removeAll
]

{ #category : 'executing' }
TFTestCallbackRunner >> returnCallback: anInvocation [

	self withCallbackStackLockDo: [
		callbackInvocationStack remove: anInvocation ifAbsent: [ self cannotReturnCallbackFromOldSession: anInvocation ] ].
	returnedInvocation := anInvocation
]

{ #category : 'accessing' }
TFTestCallbackRunner >> returnedInvocation [

	^ returnedInvocation
]
