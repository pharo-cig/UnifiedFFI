"
I'm a callback queue associated to a worker.
I handle all callbacks defined in the context of a worker.
"
Class {
	#name : 'TFCallbackQueue',
	#superclass : 'Object',
	#instVars : [
		'semaphore',
		'callbacksByAddress',
		'pendingQueue',
		'callbackProcess',
		'directCallbackProcess',
		'mutex'
	],
	#classVars : [
		'ShouldPauseOnSave',
		'UniqueInstance'
	],
	#category : 'ThreadedFFI-Callbacks',
	#package : 'ThreadedFFI',
	#tag : 'Callbacks'
}

{ #category : 'class initialization' }
TFCallbackQueue class >> initialize [

	SessionManager default
		registerSystemClassNamed: self name
		atPriority: 70.

	self startUp: true
]

{ #category : 'accessing' }
TFCallbackQueue class >> pauseOnSave: aBoolean [

	ShouldPauseOnSave := aBoolean
]

{ #category : 'testing' }
TFCallbackQueue class >> shouldPauseOnSave [

	^ ShouldPauseOnSave ifNil: [ false ]
]

{ #category : 'system startup' }
TFCallbackQueue class >> shutDown: inANewImageSession [

	inANewImageSession 
		ifTrue: [ 
			self uniqueInstance shutDown.
			UniqueInstance := nil ] 
		ifFalse: [
			self uniqueInstance pause ]
]

{ #category : 'system startup' }
TFCallbackQueue class >> startUp: inANewImageSession [

	inANewImageSession 
		ifTrue: [ self uniqueInstance startUp ]
		ifFalse: [ self uniqueInstance resume ]
]

{ #category : 'instance creation' }
TFCallbackQueue class >> uniqueInstance [

	^ UniqueInstance ifNil: [ UniqueInstance := self new ]
]

{ #category : 'accessing' }
TFCallbackQueue >> callbackProcess [
	^ callbackProcess
]

{ #category : 'accessing' }
TFCallbackQueue >> directCallbackProcess [

	(directCallbackProcess isNotNil and: [ directCallbackProcess isTerminated not ])
		ifTrue: [ ^ directCallbackProcess ].

	directCallbackProcess := [
		[ true ] whileTrue: [
			[self executeCallback: self nextPendingCallback]
				on: Exception
				fork: [ :ex | ex pass ].
			Processor activeProcess suspend ] ]
		forkAt: Processor highIOPriority
		named: 'Direct callback queue'.

	^ directCallbackProcess
]

{ #category : 'operations' }
TFCallbackQueue >> executeCallback: aCallbackInvocation [

	aCallbackInvocation ifNil: [ ^self ].
	aCallbackInvocation getHandle isNull ifTrue: [ ^self ].

	aCallbackInvocation callback: ((self lookupCallback: aCallbackInvocation callbackData)
		ifNil: [
			Stdio stdout << 'INV: ' << aCallbackInvocation getHandle printString; lf.
			self error: 'Callback not found.' ]).
	aCallbackInvocation runner executeCallback: aCallbackInvocation
]

{ #category : 'initialization' }
TFCallbackQueue >> forkCallbackProcess [

	(callbackProcess isNotNil and: [ callbackProcess isTerminated not ])
		ifTrue: [ ^ self ].

	callbackProcess := [
		[ true ] whileTrue: [
			"Block on the native callback signal. The queue is the queued channel;
			 direct callbacks are consumed by the registered GIL direct reader."
			semaphore wait.
			[ self executeCallback: self nextPendingQueuedCallback ]
				on: Exception 
				fork:  [:ex | ex pass ] ] ]
		forkAt: Processor highIOPriority
		named: 'Callback queue'
]

{ #category : 'initialization' }
TFCallbackQueue >> initialize [
	super initialize.

	mutex := Mutex new.
	semaphore := Semaphore new.
	callbacksByAddress := WeakValueDictionary new.
	pendingQueue := OrderedCollection new.
	self forkCallbackProcess
]

{ #category : 'initialization' }
TFCallbackQueue >> initializeQueue [

	| semaphoreIndex |

	[	semaphoreIndex := Smalltalk registerExternalObject: semaphore.
		self primitiveInitializeQueueWith: semaphoreIndex ]
			onErrorDo: [ :e |
				semaphoreIndex ifNotNil: [ Smalltalk unregisterExternalObject: semaphoreIndex ].
				e pass]
]

{ #category : 'private' }
TFCallbackQueue >> lookupCallback: anExternalAddress [
	"#registerCallback: and #lookupCallback: are protected by a mutex because I need to prevent
	 the execution of a collection grow while performing the lookup (this will move the elements
	 and may cause the lookup to fail).
	 Still, I am keeping a second lookup to ensure if a movement was done, I have another oportunity
	 to find the callback (just in case, I was not able to verify is actually needed)."

	^ mutex critical: [
		callbacksByAddress
			at: anExternalAddress
			ifAbsent: [
				callbacksByAddress
					at: anExternalAddress
					ifAbsent: [ nil ] ] ]
]

{ #category : 'private' }
TFCallbackQueue >> nextPendingCallback [
	| externalAddress |

	externalAddress := self primNextPendingCallback.
	externalAddress ifNil: [ ^ nil ].

	^ TFCallbackInvocation fromHandle: externalAddress
]

{ #category : 'private' }
TFCallbackQueue >> nextPendingQueuedCallback [
	"Drain only the queued callback channel. The direct callback stack is
	 thread-local to the GIL callback reader and must be consumed by its own
	 callback process, never by the polling drain."

	| externalAddress |

	externalAddress := self primNextPendingQueuedCallback.
	externalAddress ifNil: [ ^ nil ].

	^ TFCallbackInvocation fromHandle: externalAddress
]

{ #category : 'operations' }
TFCallbackQueue >> pause [

	self class shouldPauseOnSave ifFalse: [ ^ self ].
	
	self terminateProcess
]

{ #category : 'private - primitives' }
TFCallbackQueue >> primNextPendingCallback [
	<primitive: 'primitiveReadNextCallback'>

	^ self primitiveFailed
]

{ #category : 'private - primitives' }
TFCallbackQueue >> primNextPendingQueuedCallback [
	"Answer the next callback from the queued channel.

	 The queued-channel primitive was introduced together with the GIL worker.
	 VMs that predate it have a single callback channel, so fall back to the
	 legacy primitive instead of failing the polling process."

	<primitive: 'primitiveReadNextQueuedCallback'>

	^ self primNextPendingCallback
]

{ #category : 'primitives' }
TFCallbackQueue >> primitiveInitializeQueueWith: anInteger [

	<primitive: 'primitiveInitilizeCallbacks'>

	^ self primitiveFailed
]

{ #category : 'operations' }
TFCallbackQueue >> registerCallback: aCallback [
	"#registerCallback: and #lookupCallback: are protected by a mutex because I need to prevent
	 the execution of a collection grow while performing the lookup (this will move the elements
	 and may cause the lookup to fail)."

	mutex critical: [
		callbacksByAddress
			at: aCallback callbackData
			put: aCallback ]
]

{ #category : 'operations' }
TFCallbackQueue >> resume [

	self class shouldPauseOnSave ifFalse: [ ^ self ].

	self forkCallbackProcess
]

{ #category : 'system startup' }
TFCallbackQueue >> shutDown [

	self terminateProcess.
	callbacksByAddress removeAll.
	pendingQueue removeAll
]

{ #category : 'system startup' }
TFCallbackQueue >> startUp [
	"Start a new image session against a new VM. The saved callback process,
	 semaphore and registry belong to the previous session: recreate them before
	 registering the native callback queue. Reusing them can leave a callback
	 queued in the VM while the image-side process waits on a stale wakeup."

	self terminateProcess.
	semaphore := Semaphore new.
	callbacksByAddress := WeakValueDictionary new.
	pendingQueue := OrderedCollection new.
	[ self initializeQueue.
	  self forkCallbackProcess ]
		onErrorDo: [ InformativeNotification signal: 'The current VM does not support TFFI Callbacks. It will use the old implementation' ]
]

{ #category : 'initialization' }
TFCallbackQueue >> terminateProcess [

	callbackProcess ifNotNil: [
		callbackProcess terminate.
		callbackProcess := nil ].

	directCallbackProcess ifNotNil: [
		directCallbackProcess terminate.
		directCallbackProcess := nil ]
]
