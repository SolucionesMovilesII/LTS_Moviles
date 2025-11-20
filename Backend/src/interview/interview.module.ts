/* eslint-disable */
import { Module } from '@nestjs/common';
import { HttpModule } from '@nestjs/axios';
import { InterviewController } from './interview.controller';
import { InterviewAIService } from './interview-ai.service';

@Module({
  imports: [HttpModule],
  controllers: [InterviewController],
  providers: [InterviewAIService],
  exports: [InterviewAIService],
})
export class InterviewModule {}