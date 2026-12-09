"
I exercise image-side callback execution in tests without accessing a native invocation or native return continuation.
"
Class {
	#name : 'TFTestCallbackInvocation',
	#superclass : 'TFCallbackInvocation',
	#instVars : [
		'returnCompleted',
		'directTransport'
	],
	#category : 'ThreadedFFI-Tests',
	#package : 'ThreadedFFI-Tests'
}

{ #category : 'accessing' }
TFTestCallbackInvocation >> arguments [

	^ #(  )
]

{ #category : 'accessing' }
TFTestCallbackInvocation >> callbackData [

	^ callback
]

{ #category : 'accessing' }
TFTestCallbackInvocation >> directTransport: aBoolean [

	directTransport := aBoolean
]

{ #category : 'accessing' }
TFTestCallbackInvocation >> getHandle [

	^ self
]

{ #category : 'testing' }
TFTestCallbackInvocation >> isDirectTransport [

	returnCompleted == true ifTrue: [ self error: 'Transport accessed after callback return' ].
	^ directTransport == true
]

{ #category : 'testing' }
TFTestCallbackInvocation >> isNull [

	^ false
]

{ #category : 'testing' }
TFTestCallbackInvocation >> isStale [

	^ false
]

{ #category : 'operations' }
TFTestCallbackInvocation >> returnExecution [

	self executionRunner callbackInvocationStack isEmpty ifFalse: [
		self error: 'Bookkeeping must finish before native return' ].
	returnCompleted := true.
	^ true
]
