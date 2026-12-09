"
I exercise the shared GIL return implementation without creating a native worker or entering a native callback.
"
Class {
	#name : 'TFTestGILReturnRunner',
	#superclass : 'TFGILWorker',
	#category : 'ThreadedFFI-Tests',
	#package : 'ThreadedFFI-Tests'
}

{ #category : 'initialization' }
TFTestGILReturnRunner >> initialize [

	super initialize.
	callbackInvocationStack := Stack new.
	stackProtect := Semaphore forMutualExclusion
]
