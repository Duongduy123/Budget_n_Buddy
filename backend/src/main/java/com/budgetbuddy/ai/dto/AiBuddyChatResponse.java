package com.budgetbuddy.ai.dto;

import java.util.ArrayList;
import java.util.List;

public class AiBuddyChatResponse {
    private String replyText;
    private String nextStep;
    private List<String> quickOptions = new ArrayList<>();
    private List<PlaceRecommendationDto> suggestedPlaces = new ArrayList<>();
    private DailyItineraryDto itinerary;
    private ProposedActionDto proposedAction;
    private List<String> agentStepsTrace = new ArrayList<>();
    private boolean agentMode = false;

    public AiBuddyChatResponse() {}

    public AiBuddyChatResponse(String replyText, String nextStep) {
        this.replyText = replyText;
        this.nextStep = nextStep;
    }

    public String getReplyText() { return replyText; }
    public void setReplyText(String replyText) { this.replyText = replyText; }

    public String getNextStep() { return nextStep; }
    public void setNextStep(String nextStep) { this.nextStep = nextStep; }

    public List<String> getQuickOptions() { return quickOptions; }
    public void setQuickOptions(List<String> quickOptions) { this.quickOptions = quickOptions != null ? quickOptions : new ArrayList<>(); }

    public List<PlaceRecommendationDto> getSuggestedPlaces() { return suggestedPlaces; }
    public void setSuggestedPlaces(List<PlaceRecommendationDto> suggestedPlaces) { this.suggestedPlaces = suggestedPlaces != null ? suggestedPlaces : new ArrayList<>(); }

    public DailyItineraryDto getItinerary() { return itinerary; }
    public void setItinerary(DailyItineraryDto itinerary) { this.itinerary = itinerary; }

    public ProposedActionDto getProposedAction() { return proposedAction; }
    public void setProposedAction(ProposedActionDto proposedAction) { this.proposedAction = proposedAction; }

    public List<String> getAgentStepsTrace() { return agentStepsTrace; }
    public void setAgentStepsTrace(List<String> agentStepsTrace) { this.agentStepsTrace = agentStepsTrace != null ? agentStepsTrace : new ArrayList<>(); }

    public boolean isAgentMode() { return agentMode; }
    public void setAgentMode(boolean agentMode) { this.agentMode = agentMode; }
}

