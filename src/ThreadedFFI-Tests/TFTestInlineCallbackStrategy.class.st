"
I execute test callback invocations synchronously without scheduling a green process.
"
Class {
	#name : 'TFTestInlineCallbackStrategy',
	#superclass : 'Object',
	#category : 'ThreadedFFI-Tests',
	#package : 'ThreadedFFI-Tests'
}

{ #category : 'executing' }
TFTestInlineCallbackStrategy >> executeCallback: anInvocation on: aRunner [

	aRunner handleExceptionDuring: [ anInvocation execute ]
]
