/* eslint-disable */
import { IsString, MinLength, IsOptional } from 'class-validator';

export class InterviewAnswerDto {
    @IsString()
    @MinLength(5)
    question!: string;

    @IsString()
    @MinLength(5)
    answer!: string;

    @IsOptional()
    @IsString()
    language?: string; // 'es' o 'en', opcional
}
