import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http_interceptor/http_interceptor.dart';

class ExpiredTokenRetryPolicyHttp extends RetryPolicy {
  @override
  Future<bool> shouldAttemptRetryOnResponse(BaseResponse response) async {
    if (response.statusCode == 401) {
      // Perform your token refresh here.

      return true;
    }

    return false;
  }

  //   @override
  // Duration delayRetryAttemptOnResponse({required int retryAttempt}) {
  //   return const Duration(milliseconds: 250) * math.pow(2.0, retryAttempt);
  // }
}

class MyInterceptorHttp implements InterceptorContract {
  final BuildContext context;
  MyInterceptorHttp({required this.context});
  // @override
  // Future<FutureOr<bool> Function()> shouldInterceptRequest({
  //   required BaseRequest request,
  // }) async {
  //   return true;
  // }
  // shouldInterceptRequest

  @override
  Future<BaseRequest> interceptRequest({
    required BaseRequest request,
  }) async {
    // request.headers['authorization'] = '';
    // request.headers['content-type'] = 'application/json';
    //  request.headers['accept'] = '*/*';
    //     request.headers.set('content-type', 'application/json');
    // request.headers.set('accept', '*/*');
    // request.headers.set('authorization', 'Bearer $tokenUser');
    return request;
  }

  @override
  Future<BaseResponse> interceptResponse({
    required BaseResponse response,
  }) async {
    // if (response.statusCode == 401) {
    //   WidgetsBinding.instance.addPostFrameCallback((_) {
    //     RoutesV2().logIn(context: context);
    //   });
    //   return response;
    // } else {
    //   return response;
    // }
    return response;
  }

  @override
  FutureOr<bool> shouldInterceptRequest() {
    // TODO: implement shouldInterceptRequest
    return true;
  }

  @override
  FutureOr<bool> shouldInterceptResponse() {
    // TODO: implement shouldInterceptResponse
    return true;
  }
}
