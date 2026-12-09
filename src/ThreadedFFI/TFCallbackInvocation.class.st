"
I represent the callback invocation.
I have information about the activation of a given callback.
"
Class {
	#name : 'TFCallbackInvocation',
	#superclass : 'FFIExternalObject',
	#instVars : [
		'callback',
		'executionRunner'
	],
	#category : 'ThreadedFFI-Callbacks',
	#package : 'ThreadedFFI',
	#tag : 'Callbacks'
}

{ #category : 'operations' }
TFCallbackInvocation >> arguments [
	| parameterTypes argumentsAddress |

	parameterTypes := self callback parameterTypes.
	argumentsAddress := self argumentsAddress.
	argumentsAddress isNull ifTrue: [ ^ #() ].

	^ parameterTypes withIndexCollect: [ :type :idx |
		type callbackReadValue: (argumentsAddress pointerAt: 1 + ((idx - 1) * Smalltalk wordSize)) ]
]

{ #category : 'accessing' }
TFCallbackInvocation >> argumentsAddress [
	self isStale ifTrue: [ ^ ExternalAddress null ].

	^ TFBasicType pointer
		readValue: handle
		offset: 1 + (TFBasicType pointer byteSize * 2)
]

{ #category : 'accessing' }
TFCallbackInvocation >> callback [

	^ callback
]

{ #category : 'accessing' }
TFCallbackInvocation >> callback: aTFCallback [
	callback := aTFCallback
]

{ #category : 'accessing' }
TFCallbackInvocation >> callbackData [

	^ TFBasicType pointer callbackReadValue: handle
]

{ #category : 'private' }
TFCallbackInvocation >> cancelReturnWait: semaphoreIndex [
	<primitive: 'primitiveCancelCallbackReturnWait' error: errorCode>

	self primitiveFailed
]

{ #category : 'operations' }
TFCallbackInvocation >> execute [

	| returnValue transformedArguments |
	self isStale ifTrue: [ ^ self ].

	transformedArguments := [
	                        self arguments
		                        with: callback parameterTypes
		                        collect: [ :anArgument :aType | aType marshallFromPrimitive: anArgument ] ]
		                        on: Exception
		                        fork: [ :e | e debug ]
		                        return: [ self arguments ].

	[ returnValue := callback frontendCallback valueWithArguments: transformedArguments ] ensure: [
			returnValue := callback returnType marshallToPrimitive: (callback isSuccess
					                ifTrue: [ returnValue ]
					                ifFalse: [ callback frontendCallback returnOnError ]).

			self isNull ifFalse: [
					callback returnType isVoid ifFalse: [ self writeReturnValue: returnValue ].
					self executionRunner returnCallback: self ] ]
]

{ #category : 'accessing' }
TFCallbackInvocation >> executionRunner [

	^ executionRunner ifNil: [ self runner ]
]

{ #category : 'testing' }
TFCallbackInvocation >> isDirectTransport [
	"Answer whether this invocation was prepared on the direct GIL callback path
	(DIRECT_SIGNAL). Direct invocations must return through
	ptExitInterpreterToDirectGILCallback, which transfers control back to the
	native trampoline and does not resume; if the return primitive ever resumes,
	the native continuation has been stranded and the GIL handback will stall."

	<primitive: 'primitiveCallbackInvocationTransportMode' error: errorCode>

	self primitiveFailed

]

{ #category : 'testing' }
TFCallbackInvocation >> isStale [
	"Answer true when the handle does not point to a live native invocation.
	 An FFI external object restored from a previous image session keeps only
	 a tagged value (for example 0x12) instead of a native pointer."

	| address |

	address := handle.
	^ address isNil
		or: [ address isNull
		or: [ address asInteger < 16r10000 ] ]
]

{ #category : 'private' }
TFCallbackInvocation >> prepareReturnWait: semaphoreIndex [
	<primitive: 'primitivePrepareCallbackReturnWait' error: errorCode>

	self primitiveFailed
]

{ #category : 'private' }
TFCallbackInvocation >> primCallbackReturn [
	<primitive: 'primitiveCallbackReturn'>

	"It returns true if the callback can return, and false if the order is not correct and should
 	retry later"

	^ self primitiveFailed
]

{ #category : 'private' }
TFCallbackInvocation >> resolveExecutionRunnerFor: aDispatchRunner [
	"Capture the bookkeeping owner once; native callback registration stays fixed."

	^ executionRunner ifNil: [ executionRunner := self runner effectiveCallbackRunnerFor: aDispatchRunner ]
]

{ #category : 'operations' }
TFCallbackInvocation >> returnExecution [

	"It returns true if the callback can return, and false if the order is not correct and should retry later"

	^ self primCallbackReturn
		ifTrue: [ handle beNull. true ]
		ifFalse: [ false ]
]

{ #category : 'accessing' }
TFCallbackInvocation >> returnHolder [

	^ TFBasicType pointer readValue: handle offset: 1 + TFBasicType pointer byteSize
]

{ #category : 'accessing' }
TFCallbackInvocation >> runner [

	^ self callback runner
]

{ #category : 'operations' }
TFCallbackInvocation >> writeReturnValue: aValue [

	self callback returnType
		callbackWrite: aValue
		into: self returnHolder
]
