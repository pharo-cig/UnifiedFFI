"
I verify that callback dispatch and return use one execution runner while preserving the registered native runner.
"
Class {
	#name : 'TFCallbackRunnerResolutionTest',
	#superclass : 'TestCase',
	#category : 'ThreadedFFI-Tests',
	#package : 'ThreadedFFI-Tests'
}

{ #category : 'utilities' }
TFCallbackRunnerResolutionTest >> newInvocationFor: aRunner [

	| callback |
	callback := TFCallback new
		            runner: aRunner;
		            parameterTypes: #(  );
		            returnType: TFBasicType void;
		            frontendCallback: [ nil ];
		            runStrategy: TFTestInlineCallbackStrategy new;
		            yourself.
	^ TFTestCallbackInvocation new
		  callback: callback;
		  yourself
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testDefaultRunnerKeepsItself [

	| runner dispatchRunner |
	runner := TFTestCallbackRunner new.
	dispatchRunner := TFTestCallbackRunner new
		                  gilWorker: true;
		                  inGILContext: true;
		                  yourself.
	self assert: (runner effectiveCallbackRunnerFor: dispatchRunner) identicalTo: runner
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testDirectProxyCallbackUsesOwnerStack [

	| owner proxy dispatchRunner invocation |
	owner := TFTestCallbackRunner new.
	proxy := TFCallbackWorkerProxy new
		         ownerRunner: owner;
		         yourself.
	dispatchRunner := TFTestCallbackRunner new.
	invocation := self newInvocationFor: proxy.
	[
		dispatchRunner executeDirectCallback: invocation.
		self assert: owner returnedInvocation identicalTo: invocation.
		self assert: invocation executionRunner identicalTo: owner.
		self assert: owner callbackInvocationStack isEmpty.
		self assert: proxy callbackInvocationStack isNil ] ensure: [
			owner resetCallbacks.
			dispatchRunner resetCallbacks ]
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testExceptionStillReturnsThroughCapturedRunner [

	| registeredRunner dispatchRunner invocation |
	registeredRunner := TFSameThreadRunner new.
	dispatchRunner := TFTestCallbackRunner new
		                  gilWorker: true;
		                  inGILContext: true;
		                  yourself.
	invocation := self newInvocationFor: registeredRunner.
	invocation callback frontendCallback: [ Error signal: 'Expected callback test error' ].
	[
		self should: [ dispatchRunner executeDirectCallback: invocation ] raise: Error.
		self assert: dispatchRunner returnedInvocation identicalTo: invocation.
		self assert: dispatchRunner callbackInvocationStack isEmpty ] ensure: [ dispatchRunner resetCallbacks ]
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testGILReturnDoesNotReadTransportAfterNativeReturn [

	| runner invocation |
	runner := TFTestGILReturnRunner new.
	invocation := self newInvocationFor: runner.
	runner callbackInvocationStack push: invocation.
	[
		runner returnCallback: invocation.
		self assert: runner callbackInvocationStack isEmpty ] ensure: [ runner callbackInvocationStack removeAll ]
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testGILReturnRejectsResumedDirectReturn [

	| runner invocation |
	runner := TFTestGILReturnRunner new.
	invocation := self newInvocationFor: runner.
	invocation directTransport: true.
	runner callbackInvocationStack push: invocation.
	[
		self should: [ runner returnCallback: invocation ] raise: Error.
		self assert: runner callbackInvocationStack isEmpty ] ensure: [ runner callbackInvocationStack removeAll ]
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testInvocationKeepsCapturedRunnerWhenContextChanges [

	| registeredRunner dispatchRunner invocation |
	registeredRunner := TFSameThreadRunner new.
	dispatchRunner := TFTestCallbackRunner new
		                  gilWorker: true;
		                  inGILContext: true;
		                  yourself.
	invocation := self newInvocationFor: registeredRunner.
	self assert: (invocation resolveExecutionRunnerFor: dispatchRunner) identicalTo: dispatchRunner.
	dispatchRunner inGILContext: false.
	self assert: (invocation resolveExecutionRunnerFor: TFTestCallbackRunner new) identicalTo: dispatchRunner.
	self assert: invocation executionRunner identicalTo: dispatchRunner.
	self assert: invocation runner identicalTo: registeredRunner.
	self assert: invocation callback runner identicalTo: registeredRunner
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testMissingStackStillSignalsInvalidSession [

	| runner invocation |
	runner := TFTestCallbackRunner new.
	invocation := self newInvocationFor: runner.
	self should: [ runner returnCallback: invocation ] raise: TFInvalidSessionCallbackReturn
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testNestedSameThreadCallbacksShareExecutionRunner [

	| registeredRunner dispatchRunner outer inner |
	registeredRunner := TFSameThreadRunner new.
	dispatchRunner := TFTestCallbackRunner new
		                  gilWorker: true;
		                  inGILContext: true;
		                  yourself.
	outer := self newInvocationFor: registeredRunner.
	inner := self newInvocationFor: registeredRunner.
	inner callback frontendCallback: [ self assert: dispatchRunner callbackInvocationStack size equals: 2 ].
	outer callback frontendCallback: [
			self assert: dispatchRunner callbackInvocationStack size equals: 1.
			dispatchRunner executeDirectCallback: inner.
			self assert: dispatchRunner callbackInvocationStack size equals: 1 ].
	[
		dispatchRunner executeDirectCallback: outer.
		self assert: dispatchRunner returnedInvocation identicalTo: outer.
		self assert: inner executionRunner identicalTo: dispatchRunner.
		self assert: outer executionRunner identicalTo: dispatchRunner.
		self assert: dispatchRunner callbackInvocationStack isEmpty ] ensure: [ dispatchRunner resetCallbacks ]
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testOrdinaryWorkerCallbackDoesNotMoveToGILRunner [

	| registeredRunner dispatchRunner invocation |
	registeredRunner := TFTestCallbackRunner new.
	dispatchRunner := TFTestCallbackRunner new
		                  gilWorker: true;
		                  inGILContext: true;
		                  yourself.
	invocation := self newInvocationFor: registeredRunner.
	[
		dispatchRunner executeDirectCallback: invocation.
		self assert: registeredRunner returnedInvocation identicalTo: invocation.
		self assert: invocation executionRunner identicalTo: registeredRunner.
		self assert: dispatchRunner callbackInvocationStack isEmpty.
		self assert: registeredRunner callbackInvocationStack isEmpty ] ensure: [
			dispatchRunner resetCallbacks.
			registeredRunner resetCallbacks ]
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testPendingReaderDrainsEveryInvocation [
	| runner count |

	runner := TFTestCallbackRunner new.
	25 timesRepeat: [ runner queueCallback: (self newInvocationFor: runner) ].
	count := 0.
	[
		[ runner executePendingCallback ] whileTrue: [ count := count + 1 ].
		self assert: count equals: 25.
		self assert: runner callbackInvocationStack isEmpty
	] ensure: [ runner resetCallbacks ]
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testPendingReaderReportsWhetherItConsumedAnInvocation [
	| runner invocation |

	runner := TFTestCallbackRunner new.
	invocation := self newInvocationFor: runner.
	runner queueCallback: invocation.
	[
		self assert: runner executePendingCallback.
		self deny: runner executePendingCallback.
		self assert: runner returnedInvocation identicalTo: invocation
	] ensure: [ runner resetCallbacks ]
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testProxyResolvesToItsOwner [

	| owner proxy dispatchRunner |
	owner := TFTestCallbackRunner new.
	proxy := TFCallbackWorkerProxy new
		         ownerRunner: owner;
		         yourself.
	dispatchRunner := TFTestCallbackRunner new.
	self assert: (proxy effectiveCallbackRunnerFor: dispatchRunner) identicalTo: owner
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testQueuedExecutionCapturesItsRunner [

	| registeredRunner dispatchRunner invocation |
	registeredRunner := TFSameThreadRunner new.
	dispatchRunner := TFTestCallbackRunner new
		                  gilWorker: true;
		                  inGILContext: true;
		                  yourself.
	invocation := self newInvocationFor: registeredRunner.
	[
		dispatchRunner executeCallback: invocation.
		self assert: dispatchRunner returnedInvocation identicalTo: invocation.
		self assert: invocation executionRunner identicalTo: dispatchRunner.
		self assert: dispatchRunner callbackInvocationStack isEmpty ] ensure: [ dispatchRunner resetCallbacks ]
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testRepeatedSameThreadCallbacksLeaveStackEmpty [

	| registeredRunner dispatchRunner |
	registeredRunner := TFSameThreadRunner new.
	dispatchRunner := TFTestCallbackRunner new
		                  gilWorker: true;
		                  inGILContext: true;
		                  yourself.
	[
		25 timesRepeat: [
				| invocation |
				invocation := self newInvocationFor: registeredRunner.
				dispatchRunner executeDirectCallback: invocation.
				self assert: dispatchRunner returnedInvocation identicalTo: invocation.
				self assert: dispatchRunner callbackInvocationStack isEmpty ] ] ensure: [ dispatchRunner resetCallbacks ]
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testSameThreadCallbackReturnsToDispatchRunner [

	| registeredRunner dispatchRunner invocation |
	registeredRunner := TFSameThreadRunner new.
	dispatchRunner := TFTestCallbackRunner new
		                  gilWorker: true;
		                  inGILContext: true;
		                  yourself.
	invocation := self newInvocationFor: registeredRunner.
	[
		dispatchRunner executeDirectCallback: invocation.
		self assert: dispatchRunner returnedInvocation identicalTo: invocation.
		self assert: dispatchRunner callbackInvocationStack isEmpty.
		self assert: invocation runner identicalTo: registeredRunner ] ensure: [ dispatchRunner resetCallbacks ]
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testSameThreadDoesNotUseOrdinaryDispatcher [

	| runner dispatchRunner |
	runner := TFSameThreadRunner new.
	dispatchRunner := TFTestCallbackRunner new
		                  inGILContext: true;
		                  yourself.
	self assert: (runner effectiveCallbackRunnerFor: dispatchRunner) identicalTo: runner
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testSameThreadKeepsItselfOutsideGILContext [

	| runner dispatchRunner |
	runner := TFSameThreadRunner new.
	dispatchRunner := TFTestCallbackRunner new
		                  gilWorker: true;
		                  yourself.
	self assert: (runner effectiveCallbackRunnerFor: dispatchRunner) identicalTo: runner
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testSameThreadReturnFinishesBookkeepingBeforeNativeExit [
	| runner invocation |

	runner := TFSameThreadRunner new.
	(TFRunner slotNamed: #callbackInvocationStack) write: Stack new to: runner.
	(TFRunner slotNamed: #stackProtect) write: Semaphore forMutualExclusion to: runner.
	invocation := self newInvocationFor: runner.
	runner callbackInvocationStack push: invocation.
	[
		runner returnCallback: invocation.
		self assert: runner callbackInvocationStack isEmpty
	] ensure: [ runner callbackInvocationStack removeAll ]
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testSameThreadReturnStillDetectsMissingInvocation [
	| runner invocation |

	runner := TFSameThreadRunner new.
	(TFRunner slotNamed: #callbackInvocationStack) write: Stack new to: runner.
	(TFRunner slotNamed: #stackProtect) write: Semaphore forMutualExclusion to: runner.
	invocation := self newInvocationFor: runner.
	self should: [ runner returnCallback: invocation ] raise: TFInvalidSessionCallbackReturn
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testSameThreadUsesExactGILDispatcher [

	| runner dispatchRunner |
	runner := TFSameThreadRunner new.
	dispatchRunner := TFTestCallbackRunner new
		                  gilWorker: true;
		                  inGILContext: true;
		                  yourself.
	self assert: (runner effectiveCallbackRunnerFor: dispatchRunner) identicalTo: dispatchRunner
]

{ #category : 'tests' }
TFCallbackRunnerResolutionTest >> testUncapturedInvocationKeepsRegisteredRunner [

	| registeredRunner invocation |
	registeredRunner := TFTestCallbackRunner new.
	invocation := self newInvocationFor: registeredRunner.
	self assert: invocation executionRunner identicalTo: registeredRunner
]
